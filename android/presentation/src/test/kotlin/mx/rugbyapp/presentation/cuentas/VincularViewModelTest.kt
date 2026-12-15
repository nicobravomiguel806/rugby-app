package mx.rugbyapp.presentation.cuentas

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelMenor
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.ObtenerEstadoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.ObtenerMisVinculosUseCase
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.ResultadoDeVincular
import mx.rugbyapp.domain.cuentas.RolEnVinculo
import mx.rugbyapp.domain.cuentas.TipoDePerfil.FAN
import mx.rugbyapp.domain.cuentas.VincularTutorUseCase
import mx.rugbyapp.domain.cuentas.Vinculo
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test

/**
 * C-05 · «Vincular» (CP-234a, CP-234c, CP-225, CP-233). Espejo de
 * ios/Packages/Presentation/Tests/PresentationTests/VincularViewModelTests.swift.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class VincularViewModelTest {
    @Before fun setUp() { Dispatchers.setMain(UnconfinedTestDispatcher()) }
    @After fun tearDown() { Dispatchers.resetMain() }

    @Test fun `CP-234a doble toque en Vincular manda una sola llamada`() {
        val puerta = CompletableDeferred<Unit>()
        val tutela = TutelaFalsa().apply { this.puerta = puerta }
        val vm = VincularViewModel(VincularTutorUseCase(tutela))
        vm.cambiarCodigo("k7m-2qx")

        vm.enviar()
        vm.enviar()
        puerta.complete(Unit)

        assertEquals(listOf("vincular"), tutela.llamadas)
        assertEquals("normalizado antes de la red", listOf("K7M2QX"), tutela.codigosRecibidos)
        assertEquals(EstadoDeVincular.Vinculado(ResultadoDeVincular.Vinculados(TutelaFalsa.MENOR)), vm.estado.value)
    }

    @Test fun `CP-234c Reintentar conserva el codigo escrito`() {
        val tutela = TutelaFalsa().apply { error = ErrorDeTutela.SinConexion }
        val vm = VincularViewModel(VincularTutorUseCase(tutela))
        vm.cambiarCodigo("K7M2QX")

        vm.enviar()

        assertEquals(EstadoDeVincular.Error(ErrorDeTutela.SinConexion), vm.estado.value)
        assertEquals("No pudimos completar la vinculación. Revisa tu conexión", TextosDeTutela.mensajeDe(ErrorDeTutela.SinConexion))
        assertEquals("K7M2QX", vm.codigo.value)

        tutela.error = null
        vm.reintentar()

        assertEquals("el mismo código", listOf("K7M2QX", "K7M2QX"), tutela.codigosRecibidos)
        assertEquals(EstadoDeVincular.Vinculado(ResultadoDeVincular.Vinculados(TutelaFalsa.MENOR)), vm.estado.value)
    }

    @Test fun `CP-225c codigo con formato invalido no usa la red`() {
        val tutela = TutelaFalsa()
        val vm = VincularViewModel(VincularTutorUseCase(tutela))
        vm.cambiarCodigo("ABC")

        vm.enviar()

        assertEquals(EstadoDeVincular.Error(ErrorDeTutela.FormatoInvalido), vm.estado.value)
        assertEquals(emptyList<String>(), tutela.llamadas)
        tutela.error = ErrorDeTutela.CodigoInvalido
        vm.cambiarCodigo("ZZZZZZ")
        vm.enviar()
        assertEquals("Código inválido o vencido", TextosDeTutela.mensajeDe(ErrorDeTutela.CodigoInvalido))
        assertEquals(EstadoDeVincular.Error(ErrorDeTutela.CodigoInvalido), vm.estado.value)
    }
}

/** C-05 · «Mis vínculos» (CP-017, CP-229, CP-234d). */
@OptIn(ExperimentalCoroutinesApi::class)
class MisVinculosViewModelTest {
    @Before fun setUp() { Dispatchers.setMain(UnconfinedTestDispatcher()) }
    @After fun tearDown() { Dispatchers.resetMain() }

    @Test fun `CP-017 los textos de cada vinculo segun rol y estado`() {
        val tutela = TutelaFalsa().apply {
            vinculos = listOf(
                TutelaFalsa.MENOR,
                Vinculo("m-2", "", "", RolEnVinculo.SOY_TUTOR, EstadoDelVinculo.TERMINADO),
                Vinculo("t-1", "Laura", "Pérez", RolEnVinculo.SOY_MENOR, EstadoDelVinculo.FALTA_AUTORIZACION),
            )
        }
        val vm = MisVinculosViewModel(ObtenerMisVinculosUseCase(tutela), ObtenerEstadoDelMenorUseCase(PerfilFalso(), tutela, RelojFijo()), esAdulto = true)

        vm.cargar()

        assertEquals(
            listOf("Mateo Ruiz · Falta tu autorización", "Cumplió 18 años y ya administra su cuenta", "Esperando la autorización de Laura Pérez"),
            vm.vinculos.map(vm::descripcionDe),
        )
        assertEquals(listOf(true, false, false), vm.vinculos.map(vm::sePuedeAbrir))
        assertEquals("Vincular a mi hijo", vm.titulo)
        assertNull(vm.avisoDelMenor)
    }

    @Test fun `CP-234d el menor sin tutor ve que funciona como Fan`() {
        val tutela = TutelaFalsa()
        val perfil = PerfilFalso().apply { existente = Perfil("m-1", "Mateo", "Ruiz", setOf(FAN), null, FechaCivil(2011, 6, 1)) }
        val vm = MisVinculosViewModel(ObtenerMisVinculosUseCase(tutela), ObtenerEstadoDelMenorUseCase(perfil, tutela, RelojFijo()), esAdulto = false)

        vm.cargar()

        assertEquals(EstadoDelMenor.SIN_TUTOR, vm.estadoDelMenor.value)
        assertEquals("Funcionas como Fan hasta que tu mamá, papá o tutor se vincule y te autorice", vm.avisoDelMenor)
        assertEquals("Vincular a mi tutor", vm.titulo)
    }

    @Test fun `CP-233a sin red muestra el error`() {
        val tutela = TutelaFalsa().apply { error = ErrorDeTutela.SinConexion }
        val vm = MisVinculosViewModel(ObtenerMisVinculosUseCase(tutela), ObtenerEstadoDelMenorUseCase(PerfilFalso(), tutela, RelojFijo()), esAdulto = true)

        vm.cargar()

        assertEquals(EstadoDeMisVinculos.Error(ErrorDeTutela.SinConexion), vm.estado.value)
    }
}
