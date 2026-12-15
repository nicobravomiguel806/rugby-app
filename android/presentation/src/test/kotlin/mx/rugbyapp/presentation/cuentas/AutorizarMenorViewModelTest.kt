package mx.rugbyapp.presentation.cuentas

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import mx.rugbyapp.domain.cuentas.AprobarFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.AutorizarMenorUseCase
import mx.rugbyapp.domain.cuentas.CorregirFechaDelMenorUseCase
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.ValidadorDeFechaDeNacimiento
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * C-05 · «Autoriza a <nombre>» y «Perfil del menor» (CP-227, CP-231, CP-232, CP-234a). Espejo de
 * ios/Packages/Presentation/Tests/PresentationTests/AutorizarMenorViewModelTests.swift.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class AutorizarMenorViewModelTest {
    @Before fun setUp() { Dispatchers.setMain(UnconfinedTestDispatcher()) }
    @After fun tearDown() { Dispatchers.resetMain() }

    @Test fun `CP-234a doble toque en Autorizar manda una sola llamada`() {
        val puerta = CompletableDeferred<Unit>()
        val tutela = TutelaFalsa().apply { this.puerta = puerta }
        val vm = AutorizarMenorViewModel(TutelaFalsa.MENOR, AutorizarMenorUseCase(tutela))

        vm.aceptar()
        vm.aceptar()
        puerta.complete(Unit)

        assertEquals(listOf("autorizar"), tutela.llamadas)
        assertEquals(EstadoDeAutorizarMenor.Autorizado, vm.estado.value)
        assertEquals("Autoriza a Mateo", vm.titulo)
        assertEquals("Acepto en nombre de Mateo", vm.boton)
    }

    @Test fun `CP-227a un no tutor ve el error`() {
        val tutela = TutelaFalsa().apply { error = ErrorDeTutela.NoEresTutor }
        val vm = AutorizarMenorViewModel(TutelaFalsa.MENOR, AutorizarMenorUseCase(tutela))

        vm.aceptar()

        assertEquals(EstadoDeAutorizarMenor.Error(ErrorDeTutela.NoEresTutor), vm.estado.value)
    }
}

@OptIn(ExperimentalCoroutinesApi::class)
class PerfilDelMenorViewModelTest {
    @Before fun setUp() { Dispatchers.setMain(UnconfinedTestDispatcher()) }
    @After fun tearDown() { Dispatchers.resetMain() }

    private fun vm(tutela: TutelaFalsa) = PerfilDelMenorViewModel(
        TutelaFalsa.MENOR,
        AprobarFotoDelMenorUseCase(tutela),
        CorregirFechaDelMenorUseCase(ValidadorDeFechaDeNacimiento(), tutela, RelojFijo()),
        RelojFijo(),
    )

    @Test fun `CP-017 la edad se calcula con el hoy de la CDMX`() {
        assertEquals("15 años", vm(TutelaFalsa()).edad)
    }

    @Test fun `CP-232 aprobar foto`() {
        val tutela = TutelaFalsa()
        val modelo = vm(tutela)

        modelo.aprobarLaFoto()

        assertEquals(listOf("aprobarFoto"), tutela.llamadas)
        assertEquals(AccionDelPerfilDelMenor.FotoAprobada, modelo.accion.value)
    }

    @Test fun `CP-231 corregir la fecha con menos de 13 no usa la red y si lo hace adulto termina la tutela`() {
        val tutela = TutelaFalsa()
        val modelo = vm(tutela)

        modelo.corregir(FechaCivil(2015, 1, 1))
        assertEquals(AccionDelPerfilDelMenor.ErrorDeFecha(ErrorDePerfil.MenorDe13), modelo.accion.value)
        assertEquals(emptyList<String>(), tutela.llamadas)

        assertTrue("P-8: pide confirmar", modelo.terminaLaTutela(FechaCivil(2008, 12, 14)))
        modelo.corregir(FechaCivil(2008, 12, 14))
        assertEquals(AccionDelPerfilDelMenor.TutelaTerminada, modelo.accion.value)
        assertEquals(EstadoDelVinculo.TERMINADO, modelo.menor.value.estado)
    }
}
