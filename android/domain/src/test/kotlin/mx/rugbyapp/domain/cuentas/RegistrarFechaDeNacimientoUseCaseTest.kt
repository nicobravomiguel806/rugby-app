package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * C-05 · CP-222c-d y CP-233a-b: capturar la fecha de un perfil existente y el candado de arranque (D-1).
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/RegistrarFechaDeNacimientoUseCaseTests.swift.
 */
class RegistrarFechaDeNacimientoUseCaseTest {
    private val sinFecha = Perfil("u-1", "Ana", "Ruiz", setOf(TipoDePerfil.FAN), null)
    private val conFecha = Perfil("u-1", "Ana", "Ruiz", setOf(TipoDePerfil.FAN), null, fechaDeAdulto)

    private fun caso(repositorio: RepositorioDePerfilFalso) =
        RegistrarFechaDeNacimientoUseCase(ValidadorDeFechaDeNacimiento(), repositorio, RelojCivilFijo(hoyDePrueba))

    @Test fun `CP-222d guarda la fecha una vez`() {
        val repositorio = RepositorioDePerfilFalso(guardado = sinFecha)
        correr { caso(repositorio).ejecutar(fechaDeAdulto) }
        assertEquals(fechaDeAdulto, repositorio.guardado?.fechaDeNacimiento)
    }

    @Test fun `CP-222d repetir con la misma fecha es idempotente`() {
        val repositorio = RepositorioDePerfilFalso(guardado = sinFecha)
        correr { caso(repositorio).ejecutar(fechaDeAdulto) }
        correr { caso(repositorio).ejecutar(fechaDeAdulto) }
        assertEquals(fechaDeAdulto, repositorio.guardado?.fechaDeNacimiento)
    }

    @Test fun `CP-222d con otra fecha es FechaYaRegistrada`() {
        val repositorio = RepositorioDePerfilFalso(guardado = conFecha)
        assertEquals(ErrorDePerfil.FechaYaRegistrada, errorDe { caso(repositorio).ejecutar(fechaDeMenor) })
        assertEquals(fechaDeAdulto, repositorio.guardado?.fechaDeNacimiento)
    }

    @Test fun `CP-222 fecha invalida no toca la red`() {
        val repositorio = RepositorioDePerfilFalso(guardado = sinFecha)
        val casos = listOf(null to ErrorDePerfil.FechaObligatoria, FechaCivil(2020, 1, 1) to ErrorDePerfil.MenorDe13,
            FechaCivil(2030, 1, 1) to ErrorDePerfil.FechaFutura)
        for ((fecha, esperado) in casos) assertEquals(esperado, errorDe { caso(repositorio).ejecutar(fecha) })
        assertEquals(emptyList<String>(), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-233a sin red es SinConexion y no guarda nada`() {
        val repositorio = RepositorioDePerfilFalso(guardado = sinFecha).apply { errorAlRegistrarFecha = ErrorDePerfil.SinConexion }
        assertEquals(ErrorDePerfil.SinConexion, errorDe { caso(repositorio).ejecutar(fechaDeAdulto) })
        assertNull(repositorio.guardado?.fechaDeNacimiento)
    }

    @Test fun `CP-233b error del servidor llega y reintentar guarda`() {
        val repositorio = RepositorioDePerfilFalso(guardado = sinFecha).apply { errorAlRegistrarFecha = ErrorDePerfil.Desconocido }
        assertEquals(ErrorDePerfil.Desconocido, errorDe { caso(repositorio).ejecutar(fechaDeAdulto) })
        repositorio.errorAlRegistrarFecha = null
        correr { caso(repositorio).ejecutar(fechaDeAdulto) }
        assertEquals(fechaDeAdulto, repositorio.guardado?.fechaDeNacimiento)
    }

    @Test fun `CP-233c respuesta perdida y reintento con la misma fecha`() {
        val repositorio = RepositorioDePerfilFalso(guardado = sinFecha).apply { errorTrasRegistrarFecha = ErrorDePerfil.SinConexion }
        errorDe { caso(repositorio).ejecutar(fechaDeAdulto) }
        repositorio.errorTrasRegistrarFecha = null
        correr { caso(repositorio).ejecutar(fechaDeAdulto) }
        assertEquals(fechaDeAdulto, repositorio.guardado?.fechaDeNacimiento)
    }

    // ── CP-222c · HayQuePedirLaFechaDeNacimientoUseCase ──
    @Test fun `CP-222c perfil sin fecha hay que pedirla y no guarda marca`() {
        val marca = MarcaDePerfilFalsa()
        val estado = correr { HayQuePedirLaFechaDeNacimientoUseCase(RepositorioDePerfilFalso(guardado = sinFecha), marca).ejecutar("u-1") }
        assertEquals(EstadoDeLaFecha.HAY_QUE_PEDIRLA, estado)
        assertNull(marca.usuarioId)
    }

    @Test fun `CP-222c perfil con fecha esta lista y guarda marca`() {
        val marca = MarcaDePerfilFalsa()
        val estado = correr { HayQuePedirLaFechaDeNacimientoUseCase(RepositorioDePerfilFalso(guardado = conFecha), marca).ejecutar("u-1") }
        assertEquals(EstadoDeLaFecha.LISTA, estado)
        assertEquals("u-1", marca.usuarioId)
    }

    @Test fun `CP-222c sin red con marca esta lista y sin marca es SinConexion`() {
        val repositorio = RepositorioDePerfilFalso(guardado = sinFecha).apply { errorAlConsultar = ErrorDePerfil.SinConexion }
        assertEquals(EstadoDeLaFecha.LISTA, correr { HayQuePedirLaFechaDeNacimientoUseCase(repositorio, MarcaDePerfilFalsa("u-1")).ejecutar("u-1") })
        assertEquals(EstadoDeLaFecha.SIN_CONEXION, correr { HayQuePedirLaFechaDeNacimientoUseCase(repositorio, MarcaDePerfilFalsa()).ejecutar("u-1") })
    }

    @Test fun `CP-222c el candado de perfil no guarda la marca sin fecha`() {
        val marca = MarcaDePerfilFalsa()
        val estado = correr { HayQueCrearElPerfilUseCase(RepositorioDePerfilFalso(guardado = sinFecha), marca).ejecutar("u-1") }
        assertEquals(EstadoDelPerfil.LISTO, estado)
        assertNull(marca.usuarioId)
    }
}
