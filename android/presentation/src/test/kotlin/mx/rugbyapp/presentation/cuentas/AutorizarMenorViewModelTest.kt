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
import mx.rugbyapp.domain.cuentas.FotoDelMenor
import mx.rugbyapp.domain.cuentas.LeerFotoDePerfilUseCase
import mx.rugbyapp.domain.cuentas.LeerFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.ValidadorDeFechaDeNacimiento
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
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
        LeerFotoDelMenorUseCase(tutela, LeerFotoDePerfilUseCase(PerfilFalso())),
        CorregirFechaDelMenorUseCase(ValidadorDeFechaDeNacimiento(), tutela, RelojFijo()),
        RelojFijo(),
    )

    @Test fun `CP-017 la edad se calcula con el hoy de la CDMX`() {
        assertEquals("15 años", vm(TutelaFalsa()).edad)
    }

    /** R-1: al corregir la fecha, la propuesta sale del reloj de la CDMX inyectado. */
    @Test fun `CP-235d la fecha propuesta usa el hoy de la CDMX`() {
        assertEquals(FechaCivil(2008, 12, 14), vm(TutelaFalsa()).fechaPropuesta)
    }

    @Test fun `CP-232 aprobar foto`() {
        val tutela = TutelaFalsa()
        val modelo = vm(tutela)

        modelo.cargarFoto()
        modelo.aprobarLaFoto()

        assertEquals(listOf("aprobarFoto"), tutela.llamadas)
        assertEquals("manda la ruta de la foto que se mostró (H-1)", listOf("m-1/a.jpg"), tutela.rutasAprobadas)
        assertEquals(AccionDelPerfilDelMenor.FotoAprobada, modelo.accion.value)
    }

    /** H-1 (C-05 §6): el tutor ve la foto antes de aprobarla; sin foto a la vista no hay nada que aprobar. */
    @Test fun `CP-232f la foto se muestra antes de aprobar y sin foto no se aprueba`() {
        val tutela = TutelaFalsa()
        val modelo = vm(tutela)

        assertFalse(modelo.puedeAprobarFoto)
        modelo.aprobarLaFoto()
        assertEquals("sin foto a la vista no se llama al servidor", emptyList<String>(), tutela.llamadas)

        modelo.cargarFoto()
        assertEquals(FotoDelMenor("m-1/a.jpg", byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte())), modelo.foto.value)
        assertTrue(modelo.puedeAprobarFoto)

        val sinFoto = TutelaFalsa().apply { rutaDeFoto = null }
        val otro = vm(sinFoto)
        otro.cargarFoto()
        assertNull(otro.foto.value)
        assertFalse(otro.puedeAprobarFoto)
    }

    /** H-1: si el menor cambió la foto mientras el tutor veía la anterior, no se aprueba; se avisa y se muestra la nueva. */
    @Test fun `CP-232h si la foto cambio se avisa y se recarga`() {
        val tutela = TutelaFalsa()
        val modelo = vm(tutela)
        modelo.cargarFoto()

        tutela.rutaDeFoto = "m-1/b.jpg"
        modelo.aprobarLaFoto()

        assertEquals(AccionDelPerfilDelMenor.Error(ErrorDeTutela.FotoCambio), modelo.accion.value)
        assertEquals("La foto cambió. Revisa la nueva antes de aprobarla", TextosDeTutela.mensajeDe(ErrorDeTutela.FotoCambio))
        assertEquals(emptyList<String>(), tutela.rutasAprobadas)
        assertEquals("se recarga la foto nueva", "m-1/b.jpg", modelo.foto.value?.ruta)

        modelo.aprobarLaFoto()
        assertEquals(listOf("m-1/b.jpg"), tutela.rutasAprobadas)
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
