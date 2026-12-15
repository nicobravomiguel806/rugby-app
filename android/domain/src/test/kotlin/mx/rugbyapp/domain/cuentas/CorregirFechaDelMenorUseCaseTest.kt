package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * C-05 · CP-231 (Domain): el tutor vigente corrige la fecha del menor (D-10, P-8).
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/CorregirFechaDelMenorUseCaseTests.swift.
 */
class CorregirFechaDelMenorUseCaseTest {
    private fun caso(repositorio: RepositorioDeTutelaFalso) =
        CorregirFechaDelMenorUseCase(ValidadorDeFechaDeNacimiento(), repositorio, RelojCivilFijo(hoyDePrueba))

    @Test fun `CP-231a el tutor corrige la fecha`() {
        val repositorio = RepositorioDeTutelaFalso()
        correr { caso(repositorio).ejecutar("m-1", FechaCivil(2011, 7, 2)) }
        assertEquals(listOf(FechaCivil(2011, 7, 2)), repositorio.fechasCorregidas)
    }

    @Test fun `CP-231b un no tutor recibe NoEresTutor`() {
        val repositorio = RepositorioDeTutelaFalso().apply { errorAlCorregir = ErrorDeTutela.NoEresTutor }
        assertEquals(ErrorDeTutela.NoEresTutor, errorDe { caso(repositorio).ejecutar("m-1", fechaDeMenor) })
    }

    @Test fun `CP-231c con menos de 13 es MenorDe13 sin red`() {
        val repositorio = RepositorioDeTutelaFalso()
        assertEquals(ErrorDePerfil.MenorDe13, errorDe { caso(repositorio).ejecutar("m-1", FechaCivil(2014, 1, 1)) })
        assertEquals(emptyList<String>(), repositorio.bitacora.llamadas)
    }

    @Test fun `CP-231d una fecha de adulto se manda al servidor`() {
        val repositorio = RepositorioDeTutelaFalso()
        correr { caso(repositorio).ejecutar("m-1", fechaDeAdulto) }
        assertEquals(listOf(fechaDeAdulto), repositorio.fechasCorregidas)
    }
}
