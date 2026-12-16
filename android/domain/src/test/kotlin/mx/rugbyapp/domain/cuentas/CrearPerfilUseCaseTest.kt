package mx.rugbyapp.domain.cuentas

import mx.rugbyapp.domain.cuentas.ResultadoDeCrearPerfil.Creado
import mx.rugbyapp.domain.cuentas.ResultadoDeCrearPerfil.YaExistia
import mx.rugbyapp.domain.cuentas.TipoDePerfil.ARBITRO
import mx.rugbyapp.domain.cuentas.TipoDePerfil.FAN
import mx.rugbyapp.domain.cuentas.TipoDePerfil.JUGADOR
import mx.rugbyapp.domain.cuentas.TipoDePerfil.PADRE
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * C-03 · CP-014 (varios tipos), CP-173 (todo o nada y Reintentar) y CP-174a-b (dos dispositivos). Orden de C-03 §3.2.
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/CrearPerfilUseCaseTests.swift.
 */
class CrearPerfilUseCaseTest {
    private val foto = FotoOriginal(BytesDePrueba.heic)

    private fun datos(tipos: Set<TipoDePerfil> = setOf(JUGADOR, PADRE), foto: FotoOriginal? = null, fecha: FechaCivil? = fechaDeAdulto) =
        DatosDePerfil("  Daniela ", " Pérez López", tipos, foto, fecha)

    private fun caso(
        repositorio: RepositorioDePerfilFalso,
        procesador: ProcesadorDeFotoFalso = ProcesadorDeFotoFalso(repositorio.bitacora),
        marca: MarcaDePerfilFalsa = MarcaDePerfilFalsa(),
    ) = CrearPerfilUseCase(ValidadorDePerfil(), procesador, repositorio, marca, RelojCivilFijo(hoyDePrueba))

    @Test fun `CP-014 perfil con Jugador y Padre se guarda con ambos tipos`() {
        val repositorio = RepositorioDePerfilFalso()
        val marca = MarcaDePerfilFalsa()

        val resultado = correr { caso(repositorio, marca = marca).ejecutar(datos(foto = foto)) }

        val esperado = Perfil("u-1", "Daniela", "Pérez López", setOf(JUGADOR, PADRE), "u-1/foto-1.jpg", fechaDeAdulto)
        assertEquals(Creado(esperado), resultado)
        assertEquals(listOf("perfilPropio", "procesar", "subirFoto", "crearPerfil"), repositorio.bitacora.llamadas)
        assertEquals(listOf(DatosDePerfilNormalizados("Daniela", "Pérez López", setOf(JUGADOR, PADRE), fechaDeAdulto)), repositorio.datosRecibidos)
        assertEquals(listOf("u-1/foto-1.jpg"), repositorio.rutasRecibidas)
        assertEquals("se sube la foto procesada, no la original", 1, repositorio.fotosSubidas.size)
        assertEquals("P-2: guarda la marca de perfil confirmado", "u-1", marca.usuarioId)
    }

    @Test fun `CP-014 solo Fan sin foto no sube nada`() {
        val repositorio = RepositorioDePerfilFalso()

        val resultado = correr { caso(repositorio).ejecutar(datos(tipos = setOf(FAN))) }

        assertNull((resultado as Creado).perfil.rutaDeFoto)
        assertEquals(listOf("perfilPropio", "crearPerfil"), repositorio.bitacora.llamadas)
        assertEquals(listOf<String?>(null), repositorio.rutasRecibidas)
    }

    @Test fun `CP-015 datos invalidos no tocan la red`() {
        val repositorio = RepositorioDePerfilFalso()

        val e = assertThrows(ErroresDeValidacionDePerfil::class.java) {
            correr { caso(repositorio).ejecutar(DatosDePerfil("", "x", setOf(JUGADOR), fechaDeNacimiento = fechaDeAdulto)) }
        }

        assertEquals(ErroresDeValidacionDePerfil(listOf(ErrorDePerfil.NombreInvalido, ErrorDePerfil.FotoObligatoria)), e)
        assertEquals(emptyList<String>(), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-173a si falla la subida de la foto no se crea el perfil y se propaga el error`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorAlSubir = ErrorDePerfil.SinConexion }

        assertThrows(ErrorDePerfil.SinConexion::class.java) { correr { caso(repositorio).ejecutar(datos(foto = foto)) } }

        assertEquals(listOf("perfilPropio", "procesar", "subirFoto"), repositorio.bitacora.llamadas)
        assertNull(repositorio.guardado)
    }

    @Test fun `CP-173a si falla el procesado no se sube ni se crea`() {
        val repositorio = RepositorioDePerfilFalso()
        val procesador = ProcesadorDeFotoFalso(repositorio.bitacora, ErrorDePerfil.FotoNoProcesable)

        assertThrows(ErrorDePerfil.FotoNoProcesable::class.java) {
            correr { caso(repositorio, procesador).ejecutar(datos(foto = foto)) }
        }

        assertEquals(listOf("perfilPropio", "procesar"), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-173b si falla crearPerfil se borra la foto subida y se propaga el error original`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorAlCrear = ErrorDePerfil.Desconocido }
        val marca = MarcaDePerfilFalsa()

        assertThrows(ErrorDePerfil.Desconocido::class.java) { correr { caso(repositorio, marca = marca).ejecutar(datos(foto = foto)) } }

        assertEquals(
            listOf("perfilPropio", "procesar", "subirFoto", "crearPerfil", "borrarFoto(u-1/foto-1.jpg)"),
            repositorio.bitacora.llamadas,
        )
        assertTrue("no queda foto huérfana", repositorio.fotos.isEmpty())
        assertNull("no queda un perfil a medias", repositorio.guardado)
        assertNull(marca.usuarioId)
    }

    @Test fun `CP-173c si tambien falla el borrado llega el error de crearPerfil`() {
        val repositorio = RepositorioDePerfilFalso().apply {
            errorAlCrear = ErrorDePerfil.AvisoNoAceptado
            errorAlBorrar = ErrorDePerfil.SinConexion
        }

        assertThrows(ErrorDePerfil.AvisoNoAceptado::class.java) { correr { caso(repositorio).ejecutar(datos(foto = foto)) } }

        assertEquals(listOf("u-1/foto-1.jpg"), repositorio.borradas)
    }

    @Test fun `CP-173d reintentar despues de un fallo crea el perfil`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorAlCrear = ErrorDePerfil.SinConexion }
        val crear = caso(repositorio)
        assertThrows(ErrorDePerfil.SinConexion::class.java) { correr { crear.ejecutar(datos(foto = foto)) } }

        repositorio.errorAlCrear = null
        val resultado = correr { crear.ejecutar(datos(foto = foto)) }

        assertEquals("cada intento sube con un nombre nuevo", "u-1/foto-2.jpg", (resultado as Creado).perfil.rutaDeFoto)
        assertEquals(setOf("u-1/foto-2.jpg"), repositorio.fotos)
    }

    @Test fun `CP-173e sin red es SinConexion antes de subir nada`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorAlConsultar = ErrorDePerfil.SinConexion }

        assertThrows(ErrorDePerfil.SinConexion::class.java) { correr { caso(repositorio).ejecutar(datos(foto = foto)) } }

        assertEquals(listOf("perfilPropio"), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-173f respuesta perdida con el perfil guardado el reintento devuelve el existente`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorTrasGuardar = ErrorDePerfil.SinConexion }
        val marca = MarcaDePerfilFalsa()
        val crear = caso(repositorio, marca = marca)
        assertThrows(ErrorDePerfil.SinConexion::class.java) { correr { crear.ejecutar(datos(foto = foto)) } }
        assertEquals("el servidor no borra la foto que usa el perfil", setOf("u-1/foto-1.jpg"), repositorio.fotos)

        repositorio.errorTrasGuardar = null
        val resultado = correr { crear.ejecutar(datos(foto = foto)) }

        assertEquals(YaExistia(repositorio.guardado!!), resultado)
        assertEquals("el reintento no sube otra foto", 1, repositorio.fotosSubidas.size)
        assertEquals("u-1", marca.usuarioId)
    }

    @Test fun `CP-173f si el reintento llega a la RPC con el perfil ya guardado se borra la foto nueva`() {
        // La consulta del reintento todavía no ve el perfil; la RPC sí (devuelve `creado = false`).
        val existente = Perfil("u-1", "Daniela", "Pérez López", setOf(JUGADOR, PADRE), "u-1/foto-anterior.jpg")
        val repositorio = RepositorioDePerfilFalso().apply { otroDispositivoGanaConPerfil = existente }

        val resultado = correr { caso(repositorio).ejecutar(datos(foto = foto)) }

        assertEquals(YaExistia(existente), resultado)
        assertEquals(listOf("u-1/foto-1.jpg"), repositorio.borradas)
        assertEquals(setOf("u-1/foto-anterior.jpg"), repositorio.fotos)
    }

    @Test fun `CP-174a si ya hay perfil no se sube ni se crea nada`() {
        val existente = Perfil("u-1", "Ana", "Ruiz", setOf(FAN), null, fechaDeAdulto)
        val repositorio = RepositorioDePerfilFalso(guardado = existente)
        val marca = MarcaDePerfilFalsa()

        val resultado = correr { caso(repositorio, marca = marca).ejecutar(datos(foto = foto)) }

        assertEquals(YaExistia(existente), resultado)
        assertEquals(listOf("perfilPropio"), repositorio.bitacora.llamadas)
        assertEquals("u-1", marca.usuarioId)
    }

    @Test fun `CP-174b carrera en la RPC devuelve el perfil del otro dispositivo y borra la foto propia`() {
        val delOtro = Perfil("u-1", "Ana", "Ruiz", setOf(ARBITRO), "u-1/del-otro.jpg", fechaDeAdulto)
        val repositorio = RepositorioDePerfilFalso().apply { otroDispositivoGanaConPerfil = delOtro }
        val marca = MarcaDePerfilFalsa()

        val resultado = correr { caso(repositorio, marca = marca).ejecutar(datos(foto = foto)) }

        assertEquals(YaExistia(delOtro), resultado)
        assertEquals(listOf("u-1/foto-1.jpg"), repositorio.borradas)
        assertEquals(setOf("u-1/del-otro.jpg"), repositorio.fotos)
        assertEquals("u-1", marca.usuarioId)
    }

    @Test fun `CP-174b carrera sin foto propia no borra nada`() {
        val delOtro = Perfil("u-1", "Ana", "Ruiz", setOf(FAN), null)
        val repositorio = RepositorioDePerfilFalso().apply { otroDispositivoGanaConPerfil = delOtro }

        val resultado = correr { caso(repositorio).ejecutar(datos(tipos = setOf(FAN))) }

        assertEquals(YaExistia(delOtro), resultado)
        assertEquals(emptyList<String>(), repositorio.borradas)
    }

    // ── C-05 · CP-222a y CP-222c ──
    @Test fun `CP-222a sin fecha es error de validacion sin tocar la red`() {
        val repositorio = RepositorioDePerfilFalso()
        val e = assertThrows(ErroresDeValidacionDePerfil::class.java) { correr { caso(repositorio).ejecutar(datos(tipos = setOf(FAN), fecha = null)) } }
        assertEquals(ErroresDeValidacionDePerfil(listOf(ErrorDePerfil.FechaObligatoria)), e)
        assertEquals(emptyList<String>(), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-230 un menor que elige Medico no toca la red`() {
        val repositorio = RepositorioDePerfilFalso()
        val e = assertThrows(ErroresDeValidacionDePerfil::class.java) {
            correr { caso(repositorio).ejecutar(datos(tipos = setOf(TipoDePerfil.MEDICO), foto = foto, fecha = fechaDeMenor)) }
        }
        assertEquals(ErroresDeValidacionDePerfil(listOf(ErrorDePerfil.MedicoMenorDeEdad)), e)
        assertEquals(emptyList<String>(), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-222c la fecha llega a la RPC`() {
        val repositorio = RepositorioDePerfilFalso()
        correr { caso(repositorio).ejecutar(datos(tipos = setOf(FAN), fecha = fechaDeMenor)) }
        assertEquals(fechaDeMenor, repositorio.datosRecibidos.first().fechaDeNacimiento)
    }

    @Test fun `CP-222c si el perfil existente no tiene fecha no se guarda la marca`() {
        val existente = Perfil("u-1", "Ana", "Ruiz", setOf(FAN), null)
        val marca = MarcaDePerfilFalsa()
        correr { caso(RepositorioDePerfilFalso(guardado = existente), marca = marca).ejecutar(datos(tipos = setOf(FAN))) }
        assertNull(marca.usuarioId)
    }
}
