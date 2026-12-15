package mx.rugbyapp.app

import android.content.Intent
import android.net.Uri
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import mx.rugbyapp.app.cuentas.EscenarioDePruebaDePerfil
import org.junit.After
import org.junit.Assert.assertFalse
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * C-03 · CP-177 (UI): sin perfil no se entra a la app (CA-7, P-2) y el camino tipos → datos → Mi perfil (§3.8), con el
 * escenario de fakes de `EscenarioDePruebaDePerfil` (solo Debug, sin red real).
 * Espejo en iOS: ios/RugbyAppUITests/CrearPerfilUITests.swift.
 */
@RunWith(AndroidJUnit4::class)
class CrearPerfilTest {

    @get:Rule val compose = createEmptyComposeRule()
    private var escenario: ActivityScenario<MainActivity>? = null

    private fun arrancar(nombre: String) {
        EscenarioDePruebaDePerfil.actual = EscenarioDePruebaDePerfil(nombre)
        escenario = ActivityScenario.launch(MainActivity::class.java)
    }

    /** R-31 · En frío desde un enlace del correo (como `adb shell am start -d …`), con el escenario puesto. */
    private fun arrancarConEnlace(nombre: String, enlace: String) {
        EscenarioDePruebaDePerfil.actual = EscenarioDePruebaDePerfil(nombre)
        val contexto = InstrumentationRegistry.getInstrumentation().targetContext
        escenario = ActivityScenario.launch(Intent(Intent.ACTION_VIEW, Uri.parse(enlace)).setClass(contexto, MainActivity::class.java))
    }

    @After fun tearDown() {
        escenario?.close()
        EscenarioDePruebaDePerfil.actual = null
    }

    private fun hayTexto(texto: String) = compose.onAllNodesWithText(texto).fetchSemanticsNodes().isNotEmpty()
    private fun hayEtiqueta(etiqueta: String) = compose.onAllNodesWithTag(etiqueta).fetchSemanticsNodes().isNotEmpty()
    private fun esperarTexto(texto: String) = compose.waitUntil(10_000) { hayTexto(texto) }
    private fun esperarEtiqueta(etiqueta: String) = compose.waitUntil(10_000) { hayEtiqueta(etiqueta) }

    // Sin espacios en el nombre: el dex de minSdk 29 no los admite en pruebas instrumentadas.
    @Test fun cp177a_trasAceptarElAvisoSePideElPerfil() {
        arrancar("avisoPendiente")

        esperarEtiqueta("aviso.obligatorio")
        compose.onNodeWithTag("aviso.obligatorio").performScrollTo().performClick()
        compose.onNodeWithTag("aviso.aceptar").performScrollTo().performClick()

        esperarTexto("¿Cómo participas?")
    }

    @Test fun cp177b_alArrancarConSesionYAvisoSinPerfilSePideElPerfil() {
        arrancar("sinPerfil")

        esperarTexto("¿Cómo participas?")
        compose.onNodeWithTag("tipos.fan").assertIsSelected()
        compose.onNodeWithTag("tipos.medico").assertIsNotSelected()
        check(hayEtiqueta("perfil.cerrarSesion")) { "la única salida es cerrar sesión" }
        escenario?.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        compose.waitForIdle()
        check(hayTexto("¿Cómo participas?")) { "«Atrás» no sale sin perfil (CA-7)" }
    }

    @Test fun cp177c_conPerfilEntraAInicio() {
        arrancar("conPerfil")

        esperarTexto("Cuenta")
        Thread.sleep(1_500)
        compose.waitForIdle()
        check(!hayTexto("¿Cómo participas?"))
    }

    @Test fun cp177d_sinRedYSinMarcaMuestraNecesitasConexion() {
        arrancar("sinRed")

        esperarTexto("Necesitas conexión para crear tu perfil")
        check(hayEtiqueta("perfil.sinConexion.reintentar"))
    }

    @Test fun cp177d_sinRedConLaMarcaEntraAInicio() {
        arrancar("sinRedConMarca")

        esperarTexto("Cuenta")
        Thread.sleep(1_500)
        compose.waitForIdle()
        check(!hayTexto("Necesitas conexión para crear tu perfil"))
    }

    @Test fun cp177_tiposDatosYMiPerfil() {
        arrancar("sinPerfil")
        esperarEtiqueta("tipos.jugador")

        // Jugador hace la foto obligatoria (CA-5).
        compose.onNodeWithTag("tipos.jugador").performClick()
        compose.onNodeWithTag("tipos.continuar").performScrollTo().performClick()
        esperarTexto("Foto · Obligatoria")
        compose.onNodeWithTag("perfil.nombre").assert(hasText("Daniela"))
        compose.onNodeWithTag("perfil.apellidos").assert(hasText("Pérez López"))
        compose.onNodeWithTag("perfil.guardar").performScrollTo().performClick()
        esperarEtiqueta("perfil.foto.error")

        // «Atrás» vuelve a los tipos sin perder lo marcado; solo Fan → foto opcional.
        escenario?.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        esperarEtiqueta("tipos.jugador")
        compose.onNodeWithTag("tipos.jugador").assertIsSelected()
        compose.onNodeWithTag("tipos.jugador").performClick()
        compose.onNodeWithTag("tipos.continuar").performScrollTo().performClick()
        esperarTexto("Foto · Opcional")

        compose.onNodeWithTag("fecha.usar").performScrollTo().performClick() // C-05 · D-1: la fecha es obligatoria
        compose.onNodeWithTag("perfil.guardar").performScrollTo().performClick()

        esperarTexto("Mi perfil")
        compose.onNodeWithTag("miPerfil.nombre").assert(hasText("Daniela Pérez López"))
        check(hayEtiqueta("miPerfil.tipo.fan"))
        compose.onNodeWithTag("miPerfil.continuar").performScrollTo().performClick()
        esperarTexto("Cuenta")
        check(!hayTexto("Mi perfil"))
    }

    /**
     * R-31 (c) · Registro con correo: el enlace abre la sesión → «Sesión iniciada» (Cuenta activada) → Atrás → sin perfil
     * no se entra a Inicio (CA-7): vuelve el candado.
     */
    @Test fun cp177f_cerrarCuentaActivadaSinPerfilPideElPerfil() {
        arrancarConEnlace("registroConCorreo", "rugbyapp://auth-callback?code=escenario")
        esperarTexto("Crear mi perfil") // Cuenta activada

        escenario?.onActivity { it.onBackPressedDispatcher.onBackPressed() }

        esperarTexto("¿Cómo participas?")
    }

    /** R-31 (a) · Con sesión y sin perfil llega un enlace vencido → Enlace inválido → Atrás → vuelve el candado (CA-7). */
    @Test fun cp177g_cerrarEnlaceInvalidoSinPerfilPideElPerfil() {
        arrancarConEnlace("sinPerfil", "rugbyapp://auth-callback?error=access_denied&error_code=otp_expired")
        esperarEtiqueta("enlaceInvalido.correo") // R-6: solo existe en Enlace inválido

        escenario?.onActivity { it.onBackPressedDispatcher.onBackPressed() }

        esperarTexto("¿Cómo participas?")
    }

    /**
     * R-37 · Con sesión, aviso pendiente y sin perfil llega un enlace vencido → Enlace inválido → Atrás → vuelve el aviso
     * de privacidad (como al arrancar), no «¿Cómo participas?».
     */
    @Test fun cp177h_cerrarEnlaceInvalidoConAvisoPendientePideElAviso() {
        arrancarConEnlace("avisoPendiente", "rugbyapp://auth-callback?error=access_denied&error_code=otp_expired")
        esperarEtiqueta("enlaceInvalido.correo") // R-6: solo existe en Enlace inválido

        escenario?.onActivity { it.onBackPressedDispatcher.onBackPressed() }

        esperarEtiqueta("aviso.obligatorio") // primero el aviso
        assertFalse(hayTexto("¿Cómo participas?"))
    }

    @Test fun cp177e_cerrarSesionDesdeElPerfilVuelveABienvenida() {
        arrancar("sinPerfil")
        esperarEtiqueta("perfil.cerrarSesion")

        compose.onNodeWithTag("perfil.cerrarSesion").performClick()

        esperarTexto("Ya tengo cuenta")
    }
}
