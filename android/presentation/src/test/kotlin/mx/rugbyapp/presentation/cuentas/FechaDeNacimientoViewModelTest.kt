package mx.rugbyapp.presentation.cuentas

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import mx.rugbyapp.domain.cuentas.CalculadoraDeEdad
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.EtapaDeEdad
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.RegistrarFechaDeNacimientoUseCase
import mx.rugbyapp.domain.cuentas.ValidadorDeFechaDeNacimiento
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * C-05 · «Tu fecha de nacimiento» (CP-222d, CP-233, CP-235c). Espejo de
 * ios/Packages/Presentation/Tests/PresentationTests/FechaDeNacimientoViewModelTests.swift.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class FechaDeNacimientoViewModelTest {
    @Before fun setUp() { Dispatchers.setMain(UnconfinedTestDispatcher()) }
    @After fun tearDown() { Dispatchers.resetMain() }

    private fun vm(perfil: PerfilFalso, reloj: RelojFijo = RelojFijo()) =
        FechaDeNacimientoViewModel(RegistrarFechaDeNacimientoUseCase(ValidadorDeFechaDeNacimiento(), perfil, reloj), reloj)

    /**
     * R-1 (C-05 §7): «Usar esta fecha» propone «hoy − 18 años» con el hoy de la CDMX, no con el del dispositivo. A las
     * 2026-12-15 00:30 UTC (el teléfono o el runner del CI en UTC) en la CDMX todavía es 2026-12-14 18:30: la propuesta
     * es 2008-12-14 (cumple 18 hoy, adulto), no 2008-12-15 (menor).
     */
    @Test fun `CP-235d la fecha propuesta usa el hoy de la CDMX`() {
        val modelo = vm(PerfilFalso(), RelojFijo(FechaCivil(2026, 12, 14)))

        assertEquals(FechaCivil(2008, 12, 14), modelo.fechaPropuesta)
        assertEquals(EtapaDeEdad.ADULTO, CalculadoraDeEdad().etapa(modelo.fechaPropuesta, FechaCivil(2026, 12, 14)))

        val bisiesto = vm(PerfilFalso(), RelojFijo(FechaCivil(2028, 2, 29)))
        assertEquals("sin 29 de febrero en 2010: el día anterior, ya adulto", FechaCivil(2010, 2, 28), bisiesto.fechaPropuesta)
        assertEquals(EtapaDeEdad.ADULTO, CalculadoraDeEdad().etapa(bisiesto.fechaPropuesta, FechaCivil(2028, 2, 29)))
    }

    @Test fun `CP-222d guarda la fecha elegida`() {
        val perfil = PerfilFalso()
        val modelo = vm(perfil)
        modelo.elegir(2011, 6, 1)

        modelo.guardar()

        assertEquals(EstadoDeFechaDeNacimiento.Guardada, modelo.estado.value)
        assertEquals(listOf(FechaCivil(2011, 6, 1)), perfil.fechasRegistradas)
    }

    @Test fun `CP-222d sin fecha no usa la red`() {
        val perfil = PerfilFalso()
        val modelo = vm(perfil)

        modelo.guardar()

        assertEquals(EstadoDeFechaDeNacimiento.Editando(ErrorDePerfil.FechaObligatoria), modelo.estado.value)
        assertEquals(emptyList<FechaCivil>(), perfil.fechasRegistradas)
    }

    @Test fun `CP-235c con menos de 13 se muestra el mensaje de C-10`() {
        val modelo = vm(PerfilFalso())
        modelo.elegir(2014, 1, 1)

        modelo.guardar()

        assertTrue(modelo.esMenorDe13)
    }

    @Test fun `CP-233a sin red Reintentar conserva la fecha`() {
        val perfil = PerfilFalso().apply { error = ErrorDePerfil.SinConexion }
        val modelo = vm(perfil)
        modelo.elegir(1990, 5, 10)

        modelo.guardar()
        assertEquals(EstadoDeFechaDeNacimiento.Error(ErrorDePerfil.SinConexion), modelo.estado.value)
        assertEquals("No pudimos guardar tu fecha. Revisa tu conexión", TextosDeTutela.SIN_CONEXION_AL_GUARDAR_LA_FECHA)
        assertEquals(FechaCivil(1990, 5, 10), modelo.fecha.value)

        perfil.error = null
        modelo.reintentar()
        assertEquals(listOf(FechaCivil(1990, 5, 10)), perfil.fechasRegistradas)
    }

    @Test fun `CP-222d si otro dispositivo ya la guardo se da por guardada`() {
        val perfil = PerfilFalso().apply { error = ErrorDePerfil.FechaYaRegistrada }
        val modelo = vm(perfil)
        modelo.elegir(1990, 5, 10)

        modelo.guardar()

        assertEquals("la App vuelve a leer el perfil (§3.6)", EstadoDeFechaDeNacimiento.Guardada, modelo.estado.value)
    }
}
