package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * C-05 · CP-221: la fecha de nacimiento que se captura (D-1, D-3, P-7).
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/ValidadorDeFechaDeNacimientoTests.swift.
 */
class ValidadorDeFechaDeNacimientoTest {
    private val validador = ValidadorDeFechaDeNacimiento()
    private val hoy = FechaCivil(2026, 12, 14)

    @Test fun `CP-221 fecha futura es FechaFutura`() {
        assertEquals(ErrorDePerfil.FechaFutura, validador.validar(FechaCivil(2026, 12, 15), hoy))
    }

    @Test fun `CP-221 anterior a 1900 es FueraDeRango`() {
        assertEquals(ErrorDePerfil.FechaFueraDeRango, validador.validar(FechaCivil(1899, 12, 31), hoy))
        assertNull(validador.validar(FechaCivil(1900, 1, 1), hoy))
    }

    @Test fun `CP-221 un dia que no existe es FueraDeRango`() {
        assertEquals(ErrorDePerfil.FechaFueraDeRango, validador.validar(FechaCivil(2009, 2, 29), hoy))
        assertEquals(ErrorDePerfil.FechaFueraDeRango, validador.validar(FechaCivil(2009, 13, 1), hoy))
    }

    @Test fun `CP-221 menor de 13 es MenorDe13`() {
        assertEquals(ErrorDePerfil.MenorDe13, validador.validar(FechaCivil(2013, 12, 15), hoy))
    }

    @Test fun `CP-221 nula es FechaObligatoria`() {
        assertEquals(ErrorDePerfil.FechaObligatoria, validador.validar(null, hoy))
    }

    @Test fun `CP-221 trece exactos es valida`() {
        assertNull(validador.validar(FechaCivil(2013, 12, 14), hoy))
    }
}
