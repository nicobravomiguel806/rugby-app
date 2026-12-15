package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * C-05 · CP-225 (traducción en Domain), CP-224 y CP-233 (sin red, servidor, respuesta perdida). Orden de C-05 §3.2.
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/VincularTutorUseCaseTests.swift.
 */
class VincularTutorUseCaseTest {
    private val menor = Vinculo("m-1", "Mateo", "Hernández", RolEnVinculo.SOY_TUTOR, EstadoDelVinculo.FALTA_AUTORIZACION, fechaDeMenor)

    @Test fun `CP-225a codigo valido vincula`() {
        val repositorio = RepositorioDeTutelaFalso().apply { codigos = mapOf("ABC234" to menor) }
        val resultado = correr { VincularTutorUseCase(repositorio).ejecutar(" abc-234 ") }
        assertEquals(ResultadoDeVincular.Vinculados(menor), resultado)
        assertEquals(listOf("vincular(ABC234)"), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-225b el menor escribe el codigo del adulto`() {
        val tutor = Vinculo("t-1", "Laura", "Hernández", RolEnVinculo.SOY_MENOR, EstadoDelVinculo.FALTA_AUTORIZACION)
        val repositorio = RepositorioDeTutelaFalso().apply { codigos = mapOf("XYZ987" to tutor) }
        val resultado = correr { VincularTutorUseCase(repositorio).ejecutar("xyz987") }
        assertEquals(RolEnVinculo.SOY_MENOR, resultado.vinculo.rol)
    }

    @Test fun `CP-224a formato invalido no toca la red ni gasta intentos`() {
        val repositorio = RepositorioDeTutelaFalso()
        assertEquals(ErrorDeTutela.FormatoInvalido, errorDe { VincularTutorUseCase(repositorio).ejecutar("AB1") })
        assertEquals(emptyList<String>(), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-225c a f los errores del servidor llegan tal cual`() {
        val errores = listOf(ErrorDeTutela.CodigoInvalido, ErrorDeTutela.DemasiadosIntentos, ErrorDeTutela.TutorSinAviso,
            ErrorDeTutela.LimiteDeTutores, ErrorDeTutela.SinFechaDeNacimiento)
        for (error in errores) {
            val repositorio = RepositorioDeTutelaFalso().apply { errorAlVincular = error }
            assertEquals(error, errorDe { VincularTutorUseCase(repositorio).ejecutar("ABC234") })
        }
    }

    @Test fun `CP-225c codigo desconocido es CodigoInvalido`() {
        assertEquals(ErrorDeTutela.CodigoInvalido, errorDe { VincularTutorUseCase(RepositorioDeTutelaFalso()).ejecutar("ABC234") })
    }

    @Test fun `CP-225g repetir el mismo codigo es YaVinculados`() {
        val repositorio = RepositorioDeTutelaFalso().apply { codigos = mapOf("ABC234" to menor) }
        val caso = VincularTutorUseCase(repositorio)
        correr { caso.ejecutar("ABC234") }
        assertEquals(ResultadoDeVincular.YaVinculados(menor), correr { caso.ejecutar("ABC234") })
    }

    @Test fun `CP-233a sin red es SinConexion`() {
        val repositorio = RepositorioDeTutelaFalso().apply { errorAlVincular = ErrorDeTutela.SinConexion }
        assertEquals(ErrorDeTutela.SinConexion, errorDe { VincularTutorUseCase(repositorio).ejecutar("ABC234") })
    }

    @Test fun `CP-233b error del servidor es Servidor`() {
        val repositorio = RepositorioDeTutelaFalso().apply { errorAlVincular = ErrorDeTutela.Servidor }
        assertEquals(ErrorDeTutela.Servidor, errorDe { VincularTutorUseCase(repositorio).ejecutar("ABC234") })
    }

    @Test fun `CP-233c respuesta perdida y reintento es YaVinculados`() {
        val repositorio = RepositorioDeTutelaFalso().apply {
            codigos = mapOf("ABC234" to menor)
            errorTrasVincular = ErrorDeTutela.SinConexion
        }
        val caso = VincularTutorUseCase(repositorio)
        assertEquals(ErrorDeTutela.SinConexion, errorDe { caso.ejecutar("ABC234") })
        repositorio.errorTrasVincular = null
        assertEquals(ResultadoDeVincular.YaVinculados(menor), correr { caso.ejecutar("ABC234") })
    }
}

/** C-05 · CP-224 y CP-233a: generar el código, los vínculos y la foto. */
class CasosDeTutelaTest {
    @Test fun `CP-224c generar dos veces devuelve el mismo codigo`() {
        val caso = GenerarCodigoDeVinculoUseCase(RepositorioDeTutelaFalso())
        assertEquals(correr { caso.ejecutar() }, correr { caso.ejecutar() })
    }

    @Test fun `CP-233a generar sin red es SinConexion`() {
        val repositorio = RepositorioDeTutelaFalso().apply { errorAlGenerar = ErrorDeTutela.SinConexion }
        assertEquals(ErrorDeTutela.SinConexion, errorDe { GenerarCodigoDeVinculoUseCase(repositorio).ejecutar() })
    }

    @Test fun `CP-229 mis vinculos devuelve los del servidor`() {
        val terminado = Vinculo("m-1", "", "", RolEnVinculo.SOY_TUTOR, EstadoDelVinculo.TERMINADO)
        val repositorio = RepositorioDeTutelaFalso().apply { vinculos = listOf(terminado) }
        assertEquals(listOf(terminado), correr { ObtenerMisVinculosUseCase(repositorio).ejecutar() })
    }

    @Test fun `CP-232 aprobar foto llega al servidor`() {
        val repositorio = RepositorioDeTutelaFalso()
        correr { AprobarFotoDelMenorUseCase(repositorio).ejecutar("m-1", "m-1/a.jpg") }
        assertEquals(listOf("m-1"), repositorio.fotosAprobadas)
        repositorio.errorAlAprobarFoto = ErrorDeTutela.NoEresTutor
        assertEquals(ErrorDeTutela.NoEresTutor, errorDe { AprobarFotoDelMenorUseCase(repositorio).ejecutar("m-2", "m-2/a.jpg") })
    }

    /** H-1 (C-05 §6): el servidor solo aprueba la foto que el tutor vio; si el menor la cambió, `FotoCambio`. */
    @Test fun `CP-232g aprobar foto manda la ruta que vio el tutor`() {
        val repositorio = RepositorioDeTutelaFalso().apply { rutasDeFoto = mapOf("m-1" to "m-1/b.jpg") }
        assertEquals(ErrorDeTutela.FotoCambio, errorDe { AprobarFotoDelMenorUseCase(repositorio).ejecutar("m-1", "m-1/a.jpg") })
        assertEquals(emptyList<String>(), repositorio.fotosAprobadas)
        correr { AprobarFotoDelMenorUseCase(repositorio).ejecutar("m-1", "m-1/b.jpg") }
        assertEquals(listOf("m-1"), repositorio.fotosAprobadas)
        assertEquals(listOf("aprobarFoto(m-1,m-1/a.jpg)", "aprobarFoto(m-1,m-1/b.jpg)"), repositorio.bitacora.llamadas)
    }

    /** H-1: «Perfil del menor» lee la foto actual (su ruta y sus bytes) con la RLS de siempre, antes de «Aprobar foto». */
    @Test fun `CP-232f leer la foto del menor devuelve su ruta y sus bytes`() {
        val repositorio = RepositorioDeTutelaFalso()
        val lector = LectorDeFotoFalso(mapOf("m-1/a.jpg" to byteArrayOf(0xFF.toByte(), 0xD8.toByte())))
        val leer = LeerFotoDelMenorUseCase(repositorio, LeerFotoDePerfilUseCase(lector))

        assertEquals("el menor no tiene foto", null, correr { leer.ejecutar("m-1") })

        repositorio.rutasDeFoto = mapOf("m-1" to "m-1/a.jpg")
        assertEquals(FotoDelMenor("m-1/a.jpg", byteArrayOf(0xFF.toByte(), 0xD8.toByte())), correr { leer.ejecutar("m-1") })

        repositorio.rutasDeFoto = mapOf("m-1" to "m-1/b.jpg")
        assertEquals("sin los bytes no hay nada que el tutor pueda ver ni aprobar", null, correr { leer.ejecutar("m-1") })

        repositorio.errorAlLeerRuta = ErrorDeTutela.SinConexion
        assertEquals(null, correr { leer.ejecutar("m-1") })
    }
}
