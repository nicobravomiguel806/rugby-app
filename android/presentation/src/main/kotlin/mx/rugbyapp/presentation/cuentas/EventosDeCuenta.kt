package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import mx.rugbyapp.domain.cuentas.DatosDePerfilPrecargados
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.Sesion
import mx.rugbyapp.domain.cuentas.Vinculo

/**
 * C-01 · H-5: al rotar, Android recrea la Activity y la composición, y los `LaunchedEffect` vuelven a correr con el
 * mismo estado de los ViewModels. Este ViewModel también sobrevive a la rotación y recuerda, por fuente, el último
 * estado que la navegación ya atendió: la composición nueva no repite la navegación ni reinicia el aviso (sus casillas
 * y `ErrorAlCerrarSesion` se conservan). Guarda además la sesión de «Sesión iniciada» y si llegó un enlace del correo
 * (H-6). Sin lógica de negocio: solo memoria de la navegación, como `NavegacionDeCuenta` en iOS (allí `onChange` solo
 * reacciona a cambios).
 */
class EventosDeCuenta : ViewModel() {
    /** H-6 · Si en esta ejecución ya llegó un enlace del correo (solo en memoria). */
    @Volatile var llegoUnEnlace = false

    /** Sesión que muestra «Sesión iniciada»; sobrevive a la rotación. */
    var sesionActivada: Sesion? = null

    /** C-03 · La precarga del perfil en curso y el perfil que muestra «Mi perfil»; sobreviven a la rotación. */
    var precargaDelPerfil: DatosDePerfilPrecargados? = null
    var perfilGuardado: Perfil? = null

    /** C-05 · Si «Mis vínculos» se abrió como adulto y el menor elegido; sobreviven a la rotación. */
    var esAdulto: Boolean = true
    var menorElegido: Vinculo? = null

    private val atendidos = mutableMapOf<String, Any>()

    /** `true` si [estado] de [fuente] todavía no se atendió (es distinto del último atendido). */
    fun pendiente(fuente: String, estado: Any): Boolean = atendidos[fuente] != estado

    /** Marca [estado] de [fuente] como atendido. Se llama al terminar de atenderlo. */
    fun atendido(fuente: String, estado: Any) {
        atendidos[fuente] = estado
    }

    companion object {
        const val ARRANQUE = "arranque"
        const val REGISTRO = "registro"
        const val ACCESO = "acceso"
        const val AVISO = "aviso"
        // C-02 · Llevan la generación del ViewModel: cada visita a la pantalla es un ViewModel nuevo.
        const val INICIO_DE_SESION = "inicioDeSesion"
        const val NUEVA_CONTRASENA = "nuevaContrasena"
        const val ENLACE_INVALIDO = "enlaceInvalido"
        // C-03
        const val PERFIL = "perfil"
        // C-05
        const val FECHA = "fecha"
    }
}
