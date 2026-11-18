package mx.rugbyapp.presentation.cuentas

import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil.ARBITRO
import mx.rugbyapp.domain.cuentas.TipoDePerfil.ENTRENADOR
import mx.rugbyapp.domain.cuentas.TipoDePerfil.FAN
import mx.rugbyapp.domain.cuentas.TipoDePerfil.JUGADOR
import mx.rugbyapp.domain.cuentas.TipoDePerfil.MANAGER
import mx.rugbyapp.domain.cuentas.TipoDePerfil.MEDICO
import mx.rugbyapp.domain.cuentas.TipoDePerfil.PADRE
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * C-03 · «¿Cómo participas?» (CA-1, CA-2). Espejo de
 * ios/Packages/Presentation/Tests/PresentationTests/TiposDePerfilViewModelTests.swift.
 */
class TiposDePerfilViewModelTest {
    @Test fun `CP-171c Fan viene marcado y los chips en orden fijo`() {
        val vm = TiposDePerfilViewModel(setOf(FAN))

        assertEquals(setOf(FAN), vm.tipos.value)
        assertEquals("Médico sin candado (CA-3)", listOf(FAN, JUGADOR, ENTRENADOR, MANAGER, MEDICO, ARBITRO, PADRE), vm.opciones)
    }

    @Test fun `CP-014 se eligen varios tipos y Fan se desmarca`() {
        val vm = TiposDePerfilViewModel(setOf(FAN))

        vm.alternar(JUGADOR)
        vm.alternar(PADRE)
        vm.alternar(FAN)

        assertEquals(setOf(JUGADOR, PADRE), vm.tipos.value)
        assertTrue(vm.continuar())
        assertNull(vm.error.value)
    }

    @Test fun `CP-171b sin tipos no continua`() {
        val vm = TiposDePerfilViewModel(setOf(FAN))

        vm.alternar(FAN)

        assertFalse(vm.continuar())
        assertEquals(ErrorDePerfil.SinTipos, vm.error.value)
        vm.alternar(ARBITRO)
        assertNull("al elegir otro tipo se quita el error", vm.error.value)
        assertTrue(vm.continuar())
    }
}
