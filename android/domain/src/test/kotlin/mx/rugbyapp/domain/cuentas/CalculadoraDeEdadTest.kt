package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * C-05 · CP-220 (a, c) y CP-236: la edad y la etapa en los límites, con el 29 de febrero que cumple el 1 de marzo en
 * años no bisiestos (P-6). Mismos casos que ios/Packages/Domain/Tests/DomainTests/CalculadoraDeEdadTests.swift.
 * CP-220b (hora de la CDMX) está en :data, RelojCivilDelSistemaTest.
 */
class CalculadoraDeEdadTest {
    private val calculadora = CalculadoraDeEdad()
    private fun f(a: Int, m: Int, d: Int) = FechaCivil(a, m, d)

    @Test fun `CP-220a etapa en los limites`() {
        val hoy = f(2026, 12, 14)
        assertEquals(EtapaDeEdad.MENOR_DE_13, calculadora.etapa(f(2013, 12, 15), hoy))
        assertEquals(EtapaDeEdad.MENOR, calculadora.etapa(f(2013, 12, 14), hoy))
        assertEquals(EtapaDeEdad.MENOR, calculadora.etapa(f(2008, 12, 15), hoy))
        assertEquals(EtapaDeEdad.ADULTO, calculadora.etapa(f(2008, 12, 14), hoy))
        assertNull(calculadora.etapa(null, hoy))
    }

    @Test fun `CP-220a edad en anios cumplidos`() {
        assertEquals(15, calculadora.edad(f(2011, 6, 1), f(2026, 12, 14)))
        assertEquals(17, calculadora.edad(f(2008, 12, 15), f(2026, 12, 14)))
        assertEquals(18, calculadora.edad(f(2008, 12, 14), f(2026, 12, 14)))
        assertEquals(36, calculadora.edad(f(1990, 1, 1), f(2026, 12, 31)))
    }

    @Test fun `CP-220c nacido el 29 de febrero cumple el 1 de marzo en anios no bisiestos`() {
        val nacimiento = f(2008, 2, 29)
        assertEquals(f(2026, 3, 1), calculadora.cumpleanos(nacimiento, 18))
        assertEquals(f(2024, 2, 29), calculadora.cumpleanos(nacimiento, 16))
        assertEquals(f(2026, 3, 1), calculadora.cumpleanos(f(2008, 3, 1), 18))
        assertEquals(EtapaDeEdad.MENOR, calculadora.etapa(nacimiento, f(2026, 2, 28)))
        assertEquals(EtapaDeEdad.ADULTO, calculadora.etapa(nacimiento, f(2026, 3, 1)))
        assertEquals(17, calculadora.edad(nacimiento, f(2026, 2, 28)))
        assertEquals(16, calculadora.edad(nacimiento, f(2024, 2, 29)))
    }

    @Test fun `CP-220c el 13 de quien nacio el 29 de febrero`() {
        assertEquals(EtapaDeEdad.MENOR_DE_13, calculadora.etapa(f(2012, 2, 29), f(2025, 2, 28)))
        assertEquals(EtapaDeEdad.MENOR, calculadora.etapa(f(2012, 2, 29), f(2025, 3, 1)))
    }

    @Test fun `CP-236 FechaCivil ordena y se lee en ISO`() {
        assertTrue(f(2008, 12, 14) < f(2008, 12, 15))
        assertTrue(f(2008, 11, 30) < f(2008, 12, 1))
        assertEquals("2008-02-09", f(2008, 2, 9).toString())
        assertEquals(f(2008, 2, 29), FechaCivil.desdeISO("2008-02-29"))
        assertNull(FechaCivil.desdeISO("2009-02-29"))
        assertNull(FechaCivil.desdeISO("2009-2-1"))
        assertNull(FechaCivil.desdeISO("hola"))
    }
}
