package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Test

/**
 * C-05 · CP-224a y CP-236: el código escrito se normaliza y se revisa antes de la red (P-11).
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/CodigoDeVinculoTests.swift.
 */
class CodigoDeVinculoTest {
    @Test fun `CP-224a normaliza espacios guiones y minusculas`() {
        assertEquals("ABC234", CodigoDeVinculo.desde("abc234").valor)
        assertEquals("ABC234", CodigoDeVinculo.desde("  ABC-234 ").valor)
        assertEquals("ABC234", CodigoDeVinculo.desde("a b c 2 3 4").valor)
        assertEquals("XYZ987", CodigoDeVinculo.desde("\tXyZ\n9-8-7").valor)
    }

    @Test fun `CP-224a rechaza lo que no son 6 caracteres del alfabeto`() {
        for (texto in listOf("", "ABC23", "ABC2345", "ABC10O", "ABCI23", "ABC 23!", "ÁBC234", "ABC_34")) {
            assertThrows("«$texto»", ErrorDeTutela.FormatoInvalido::class.java) { CodigoDeVinculo.desde(texto) }
        }
    }

    @Test fun `CP-224a el alfabeto tiene 32 simbolos sin confusiones`() {
        assertEquals(32, CodigoDeVinculo.ALFABETO.toSet().size)
        for (confuso in listOf('0', '1', 'I', 'O')) assertFalse(confuso in CodigoDeVinculo.ALFABETO)
    }
}
