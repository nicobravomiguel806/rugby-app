package mx.rugbyapp.app

import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import mx.rugbyapp.app.cuentas.EscenarioDePruebaDePerfil
import org.junit.After
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * C-05 · CP-235 (UI): el candado de la fecha de nacimiento y la entrada a la tutela (§3.8), con el escenario de fakes de
 * `EscenarioDePruebaDePerfil` (solo Debug, sin red real). CP-235b está en `CrearPerfilTest.cp177_tiposDatosYMiPerfil`;
 * CP-235c (menos de 13) en las pruebas de ViewModel. Espejo en iOS: ios/RugbyAppUITests/TutelaUITests.swift.
 */
@RunWith(AndroidJUnit4::class)
class TutelaTest {

    @get:Rule val compose = createEmptyComposeRule()
    private var escenario: ActivityScenario<MainActivity>? = null

    private fun arrancar(nombre: String) {
        EscenarioDePruebaDePerfil.actual = EscenarioDePruebaDePerfil(nombre)
        escenario = ActivityScenario.launch(MainActivity::class.java)
    }

    @After fun tearDown() {
        escenario?.close()
        EscenarioDePruebaDePerfil.actual = null
    }

    private fun hayTexto(texto: String) = compose.onAllNodesWithText(texto).fetchSemanticsNodes().isNotEmpty()
    private fun hayEtiqueta(etiqueta: String) = compose.onAllNodesWithTag(etiqueta).fetchSemanticsNodes().isNotEmpty()
    private fun esperarTexto(texto: String) = compose.waitUntil(10_000) { hayTexto(texto) }
    private fun esperarEtiqueta(etiqueta: String) = compose.waitUntil(10_000) { hayEtiqueta(etiqueta) }

    private fun guardarLaFechaPropuesta() {
        esperarEtiqueta("fecha.usar")
        compose.onNodeWithTag("fecha.usar").performScrollTo().performClick()
        compose.onNodeWithTag("fecha.guardar").performScrollTo().performClick()
        esperarTexto("Mi perfil")
    }

    @Test fun cp235a_perfilSinFechaPideLaFechaAntesDeInicioYNoSePuedeSaltar() {
        arrancar("conPerfilSinFecha")

        esperarTexto("Tu fecha de nacimiento")
        check(hayTexto("La necesitamos para proteger a los menores de edad"))
        check(hayEtiqueta("fecha.cerrarSesion")) { "la única salida es cerrar sesión" }
        escenario?.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        compose.waitForIdle()
        check(hayTexto("Tu fecha de nacimiento")) { "«Atrás» no la salta (D-1)" }
        compose.onNodeWithTag("fecha.guardar").performScrollTo().performClick()
        esperarEtiqueta("fecha.error") // sin fecha no se guarda
    }

    @Test fun cp235d_elAdultoVeVincularAMiHijoYGeneraUnCodigo() {
        arrancar("conPerfilSinFecha")
        guardarLaFechaPropuesta()

        esperarEtiqueta("miPerfil.vincular")
        compose.onNodeWithTag("miPerfil.vincular").assert(hasText("Vincular a mi hijo"))
        compose.onNodeWithTag("miPerfil.vincular").performScrollTo().performClick()

        esperarEtiqueta("vinculos.generar")
        check(hayTexto("Vincular a mi hijo"))
        compose.onNodeWithTag("vinculos.generar").performScrollTo().performClick()
        esperarEtiqueta("codigo.valor")
        compose.onNodeWithTag("codigo.valor").assert(hasText("K7M2QX"))
        compose.onNodeWithTag("codigo.vence").assert(hasText("Vence el", substring = true))
    }

    @Test fun cp235d_elMenorVeVincularAMiTutorYQueFuncionaComoFan() {
        arrancar("menorSinFecha")
        guardarLaFechaPropuesta()

        esperarEtiqueta("miPerfil.vincular")
        compose.onNodeWithTag("miPerfil.vincular").assert(hasText("Vincular a mi tutor"))
        esperarEtiqueta("miPerfil.avisoDelMenor") // CP-234d
    }

    /** R-2 (PO 2026-12-15): con sesión, perfil y fecha, la hoja «Cuenta» lleva a «Mi perfil» y de ahí a Mis vínculos. */
    @Test fun cp237b_conPerfilLaHojaCuentaLlevaAMiPerfilYAMisVinculos() {
        arrancar("conPerfil")
        esperarTexto("Cuenta")
        compose.onNodeWithText("Cuenta").performClick()

        esperarEtiqueta("acceso.miPerfil")
        compose.onNodeWithTag("acceso.miPerfil").assert(hasText("Mi perfil"))
        compose.onNodeWithTag("acceso.miPerfil").performClick()

        esperarEtiqueta("miPerfil.vincular")
        compose.onNodeWithTag("miPerfil.vincular").assert(hasText("Vincular a mi hijo"))
        compose.onNodeWithTag("miPerfil.vincular").performScrollTo().performClick()

        esperarEtiqueta("vinculos.generar")
        check(hayTexto("Vincular a mi hijo"))
    }
}
