package mx.rugbyapp.presentation.cuentas

import java.time.ZoneId
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.GenerarCodigoDeVinculoUseCase
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * C-05 · «Código de vínculo» (CP-224, CP-234b). Espejo de
 * ios/Packages/Presentation/Tests/PresentationTests/CodigoDeVinculoViewModelTests.swift.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class CodigoDeVinculoViewModelTest {
    @Before fun setUp() { Dispatchers.setMain(UnconfinedTestDispatcher()) }
    @After fun tearDown() { Dispatchers.resetMain() }

    @Test fun `CP-234b el codigo mostrado indica cuando vence`() {
        val tutela = TutelaFalsa() // vence 2026-12-16 18:30 UTC = 12:30 p. m. en la CDMX
        val vm = CodigoDeVinculoViewModel(GenerarCodigoDeVinculoUseCase(tutela), esAdulto = true, zona = ZoneId.of("America/Mexico_City"))

        vm.cargar()

        assertEquals("K7M2QX", vm.codigo)
        val vence = vm.vence.orEmpty()
        assertTrue(vence, vence.startsWith("Vence el 16 de diciembre"))
        assertTrue(vence, vence.contains("12:30"))
        assertEquals("Compártelo solo con tu hijo o hija", vm.aviso)
    }

    @Test fun `CP-233a sin red muestra el error y Reintentar lo pide otra vez`() {
        val tutela = TutelaFalsa().apply { error = ErrorDeTutela.SinConexion }
        val vm = CodigoDeVinculoViewModel(GenerarCodigoDeVinculoUseCase(tutela), esAdulto = false)

        vm.cargar()
        assertEquals(EstadoDeCodigoDeVinculo.Error(ErrorDeTutela.SinConexion), vm.estado.value)
        assertNull(vm.vence)

        tutela.error = null
        vm.cargar()
        assertEquals("K7M2QX", vm.codigo)
        assertEquals("Compártelo solo con tu mamá, papá o tutor", vm.aviso)
    }
}
