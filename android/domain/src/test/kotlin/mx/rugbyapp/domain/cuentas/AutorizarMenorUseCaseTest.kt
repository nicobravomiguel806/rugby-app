package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.CountDownLatch
import kotlin.concurrent.thread

/**
 * C-05 · CP-227 (Domain) y CP-233a, CP-233d: el tutor acepta el aviso en nombre del menor (D-11).
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/AutorizarMenorUseCaseTests.swift.
 */
class AutorizarMenorUseCaseTest {
    @Test fun `CP-227 manda la version vigente del aviso`() {
        val repositorio = RepositorioDeTutelaFalso()
        assertTrue(correr { AutorizarMenorUseCase(repositorio).ejecutar("m-1") })
        assertEquals(listOf(AvisoDePrivacidad.VERSION_VIGENTE), repositorio.versionesRecibidas)
    }

    @Test fun `CP-227d aceptar dos veces la misma version no duplica`() {
        val repositorio = RepositorioDeTutelaFalso()
        val caso = AutorizarMenorUseCase(repositorio)
        assertEquals(listOf(true, false), listOf(correr { caso.ejecutar("m-1") }, correr { caso.ejecutar("m-1") }))
        assertEquals(1, repositorio.consentimientos.size)
    }

    @Test fun `CP-227a un no tutor recibe NoEresTutor`() {
        val repositorio = RepositorioDeTutelaFalso().apply { errorAlAutorizar = ErrorDeTutela.NoEresTutor }
        assertEquals(ErrorDeTutela.NoEresTutor, errorDe { AutorizarMenorUseCase(repositorio).ejecutar("m-1") })
    }

    @Test fun `CP-233a sin red es SinConexion`() {
        val repositorio = RepositorioDeTutelaFalso().apply { errorAlAutorizar = ErrorDeTutela.SinConexion }
        assertEquals(ErrorDeTutela.SinConexion, errorDe { AutorizarMenorUseCase(repositorio).ejecutar("m-1") })
        assertTrue(repositorio.consentimientos.isEmpty())
    }

    @Test fun `CP-233d dos dispositivos autorizan a la vez y queda una fila`() {
        val repositorio = RepositorioDeTutelaFalso()
        val caso = AutorizarMenorUseCase(repositorio)
        val salida = CountDownLatch(1)
        val resultados = java.util.Collections.synchronizedList(mutableListOf<Boolean>())
        val hilos = List(2) { thread { salida.await(); resultados += correr { caso.ejecutar("m-1") } } }
        salida.countDown()
        hilos.forEach { it.join() }
        assertEquals(1, resultados.count { it })
        assertEquals(1, repositorio.consentimientos.size)
    }
}
