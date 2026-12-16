package mx.rugbyapp.app

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import dagger.hilt.android.AndroidEntryPoint
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import mx.rugbyapp.app.cuentas.ObtenedorDeCredencialGoogle
import mx.rugbyapp.app.cuentas.PreparacionDelArranque
import mx.rugbyapp.data.cuentas.ClienteSupabase
import mx.rugbyapp.domain.cuentas.AceptarAvisoDePrivacidadUseCase
import mx.rugbyapp.domain.cuentas.CerrarSesionUseCase
import mx.rugbyapp.domain.cuentas.CerrarRecuperacionAbandonadaUseCase
import mx.rugbyapp.domain.cuentas.ConfirmarCorreoUseCase
import mx.rugbyapp.domain.cuentas.ConfirmarRecuperacionDeContrasenaUseCase
import mx.rugbyapp.domain.cuentas.ConsultarAvisoAceptadoUseCase
import mx.rugbyapp.domain.cuentas.CrearPerfilUseCase
import mx.rugbyapp.domain.cuentas.AprobarFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.AutorizarMenorUseCase
import mx.rugbyapp.domain.cuentas.CorregirFechaDelMenorUseCase
import mx.rugbyapp.domain.cuentas.EstadoDeLaFecha
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.GenerarCodigoDeVinculoUseCase
import mx.rugbyapp.domain.cuentas.HayQuePedirLaFechaDeNacimientoUseCase
import mx.rugbyapp.domain.cuentas.ObtenerEstadoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.ObtenerMisVinculosUseCase
import mx.rugbyapp.domain.cuentas.ObtenerPerfilPropioUseCase
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.RegistrarFechaDeNacimientoUseCase
import mx.rugbyapp.domain.cuentas.RelojCivil
import mx.rugbyapp.domain.cuentas.RolEnVinculo
import mx.rugbyapp.domain.cuentas.VincularTutorUseCase
import mx.rugbyapp.domain.cuentas.Vinculo
import mx.rugbyapp.presentation.cuentas.AutorizarMenorScreen
import mx.rugbyapp.presentation.cuentas.AutorizarMenorViewModel
import mx.rugbyapp.presentation.cuentas.CodigoDeVinculoScreen
import mx.rugbyapp.presentation.cuentas.CodigoDeVinculoViewModel
import mx.rugbyapp.presentation.cuentas.EstadoDeAutorizarMenor
import mx.rugbyapp.presentation.cuentas.EstadoDeFechaDeNacimiento
import mx.rugbyapp.presentation.cuentas.EstadoDeVincular
import mx.rugbyapp.presentation.cuentas.FechaDeNacimientoScreen
import mx.rugbyapp.presentation.cuentas.FechaDeNacimientoViewModel
import mx.rugbyapp.presentation.cuentas.MisVinculosScreen
import mx.rugbyapp.presentation.cuentas.MisVinculosViewModel
import mx.rugbyapp.presentation.cuentas.PerfilDelMenorScreen
import mx.rugbyapp.presentation.cuentas.PerfilDelMenorViewModel
import mx.rugbyapp.presentation.cuentas.VincularScreen
import mx.rugbyapp.presentation.cuentas.VincularViewModel
import mx.rugbyapp.domain.cuentas.DatosDePerfilPrecargados
import mx.rugbyapp.domain.cuentas.DescargarFotoDePrecargaUseCase
import mx.rugbyapp.domain.cuentas.EstadoDelPerfil
import mx.rugbyapp.domain.cuentas.HayQueCrearElPerfilUseCase
import mx.rugbyapp.domain.cuentas.LeerFotoDePerfilUseCase
import mx.rugbyapp.domain.cuentas.LeerFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.PrecargarPerfilUseCase
import mx.rugbyapp.domain.cuentas.TipoDePerfil
import mx.rugbyapp.domain.cuentas.HayQuePedirElAvisoAlArrancarUseCase
import mx.rugbyapp.domain.cuentas.IniciarSesionConCorreoUseCase
import mx.rugbyapp.domain.cuentas.IniciarSesionUseCase
import mx.rugbyapp.domain.cuentas.ObtenerSesionActualUseCase
import mx.rugbyapp.domain.cuentas.PedirRecuperacionDeContrasenaUseCase
import mx.rugbyapp.domain.cuentas.RechazarAvisoDePrivacidadUseCase
import mx.rugbyapp.domain.cuentas.ReenviarVerificacionUseCase
import mx.rugbyapp.domain.cuentas.ErrorDeRegistro
import mx.rugbyapp.domain.cuentas.RegistrarUsuarioUseCase
import mx.rugbyapp.domain.cuentas.RestablecerContrasenaUseCase
import mx.rugbyapp.domain.cuentas.Sesion
import mx.rugbyapp.domain.rules.ObtenerModalidadesUseCase
import mx.rugbyapp.presentation.cuentas.AccesoScreen
import mx.rugbyapp.presentation.cuentas.AccesoViewModel
import mx.rugbyapp.presentation.cuentas.AvisoDePrivacidadScreen
import mx.rugbyapp.presentation.cuentas.AvisoDePrivacidadViewModel
import mx.rugbyapp.presentation.cuentas.BienvenidaScreen
import mx.rugbyapp.presentation.cuentas.CrearPerfilScreen
import mx.rugbyapp.presentation.cuentas.CrearPerfilViewModel
import mx.rugbyapp.presentation.cuentas.CuentaActivadaScreen
import mx.rugbyapp.presentation.cuentas.EstadoDeCrearPerfil
import mx.rugbyapp.presentation.cuentas.EnlaceInvalidoScreen
import mx.rugbyapp.presentation.cuentas.EnlaceInvalidoViewModel
import mx.rugbyapp.presentation.cuentas.EstadoDeInicioDeSesion
import mx.rugbyapp.presentation.cuentas.EstadoDeNuevaContrasena
import mx.rugbyapp.presentation.cuentas.EstadoDeAcceso
import mx.rugbyapp.presentation.cuentas.EstadoDeRegistro
import mx.rugbyapp.presentation.cuentas.EstadoDelAviso
import mx.rugbyapp.presentation.cuentas.EventosDeCuenta
import mx.rugbyapp.presentation.cuentas.IniciarSesionScreen
import mx.rugbyapp.presentation.cuentas.IniciarSesionViewModel
import mx.rugbyapp.presentation.cuentas.NuevaContrasenaScreen
import mx.rugbyapp.presentation.cuentas.NuevaContrasenaViewModel
import mx.rugbyapp.presentation.cuentas.MiPerfilScreen
import mx.rugbyapp.presentation.cuentas.MiPerfilViewModel
import mx.rugbyapp.presentation.cuentas.PerfilSinConexionScreen
import mx.rugbyapp.presentation.cuentas.RecuperarContrasenaScreen
import mx.rugbyapp.presentation.cuentas.RecuperarContrasenaViewModel
import mx.rugbyapp.presentation.cuentas.RegistroScreen
import mx.rugbyapp.presentation.cuentas.RegistroViewModel
import mx.rugbyapp.presentation.cuentas.TipoDeEnlace
import mx.rugbyapp.presentation.cuentas.TiposDePerfilScreen
import mx.rugbyapp.presentation.cuentas.TiposDePerfilViewModel
import mx.rugbyapp.presentation.cuentas.VerificaTuCorreoScreen
import mx.rugbyapp.presentation.inicio.InicioScreen
import mx.rugbyapp.presentation.inicio.InicioViewModel

/**
 * Navegación base (CA-6): un NavHost con las rutas de Inicio y de la cuenta. Hilt inyecta los casos de uso y la
 * Activity crea los ViewModels con una fábrica, para que :presentation no dependa de Hilt (ADR 0005).
 * C-01 · Rutas `bienvenida`, `registro`, `verifica`, `aviso`, `activada` y `proximamente` (§3.6 del contrato). El enlace
 * `rugbyapp://auth-callback` llega por el intent de arranque o por `onNewIntent` (singleTop, ADR 0008).
 * C-02 · Rutas `iniciar_sesion`, `recuperar`, `nueva_contrasena` y `enlace_invalido`; el enlace
 * `rugbyapp://recuperar-contrasena`; y el arranque serializado (PreparacionDelArranque) antes del aviso y los enlaces.
 * C-03 · Rutas `tipos_de_perfil`, `datos_de_perfil`, `mi_perfil` y `perfil_sin_conexion` (§3.8) con el candado de CA-7
 * después de aceptar el aviso, al arrancar y después de iniciar sesión. `proximamente` ya no existe.
 * C-05 · Ruta `fecha_de_nacimiento` (candado de D-1, después del de perfil) y las de la tutela: `mis_vinculos`,
 * `codigo_de_vinculo`, `vincular`, `autorizar_menor` y `perfil_del_menor` (§3.8).
 * Espejo en iOS: RugbyAppApp.swift y NavegacionDeCuenta.swift.
 */
@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    @Inject lateinit var obtenerModalidades: ObtenerModalidadesUseCase
    @Inject lateinit var iniciarSesion: IniciarSesionUseCase
    @Inject lateinit var obtenerSesionActual: ObtenerSesionActualUseCase
    @Inject lateinit var cerrarSesion: CerrarSesionUseCase
    @Inject lateinit var obtenedorDeGoogle: ObtenedorDeCredencialGoogle
    @Inject lateinit var registrarUsuario: RegistrarUsuarioUseCase
    @Inject lateinit var reenviarVerificacion: ReenviarVerificacionUseCase
    @Inject lateinit var confirmarCorreo: ConfirmarCorreoUseCase
    @Inject lateinit var aceptarAviso: AceptarAvisoDePrivacidadUseCase
    @Inject lateinit var consultarAviso: ConsultarAvisoAceptadoUseCase
    @Inject lateinit var rechazarAviso: RechazarAvisoDePrivacidadUseCase
    @Inject lateinit var hayQuePedirElAvisoAlArrancar: HayQuePedirElAvisoAlArrancarUseCase
    @Inject lateinit var iniciarSesionConCorreo: IniciarSesionConCorreoUseCase
    @Inject lateinit var pedirRecuperacion: PedirRecuperacionDeContrasenaUseCase
    @Inject lateinit var confirmarRecuperacion: ConfirmarRecuperacionDeContrasenaUseCase
    @Inject lateinit var restablecerContrasena: RestablecerContrasenaUseCase
    @Inject lateinit var cerrarRecuperacionAbandonada: CerrarRecuperacionAbandonadaUseCase
    @Inject lateinit var preparacion: PreparacionDelArranque
    // C-03
    @Inject lateinit var hayQueCrearElPerfil: HayQueCrearElPerfilUseCase
    @Inject lateinit var crearPerfil: CrearPerfilUseCase
    @Inject lateinit var precargarPerfil: PrecargarPerfilUseCase
    @Inject lateinit var descargarFotoDePrecarga: DescargarFotoDePrecargaUseCase
    @Inject lateinit var leerFotoDePerfil: LeerFotoDePerfilUseCase
    // C-05
    @Inject lateinit var reloj: RelojCivil
    @Inject lateinit var hayQuePedirLaFecha: HayQuePedirLaFechaDeNacimientoUseCase
    @Inject lateinit var registrarFecha: RegistrarFechaDeNacimientoUseCase
    @Inject lateinit var obtenerPerfilPropio: ObtenerPerfilPropioUseCase
    @Inject lateinit var obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase
    @Inject lateinit var obtenerMisVinculos: ObtenerMisVinculosUseCase
    @Inject lateinit var generarCodigo: GenerarCodigoDeVinculoUseCase
    @Inject lateinit var vincularTutor: VincularTutorUseCase
    @Inject lateinit var autorizarMenor: AutorizarMenorUseCase
    @Inject lateinit var aprobarFotoDelMenor: AprobarFotoDelMenorUseCase
    @Inject lateinit var leerFotoDelMenor: LeerFotoDelMenorUseCase
    @Inject lateinit var corregirFechaDelMenor: CorregirFechaDelMenorUseCase

    /**
     * H-5 · Qué estados ya atendió la navegación y la sesión de «Sesión iniciada». Es un ViewModel: sobrevive a la
     * rotación, así que los `LaunchedEffect` de la composición nueva no repiten lo que ya hizo la anterior.
     * H-6 · También anota si llegó un enlace del correo, para que el arranque no pida el aviso.
     */
    private val eventos: EventosDeCuenta by viewModels()

    /** Enlace de verificación pendiente de procesar. Solo en memoria. */
    private val enlaces = MutableStateFlow<String?>(null)
    /** C-02 · Enlace de recuperación pendiente de procesar. Solo en memoria. */
    private val enlacesDeRecuperacion = MutableStateFlow<String?>(null)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        obtenedorDeGoogle.vincular(this) // Credential Manager necesita el contexto de la Activity
        if (savedInstanceState == null) recibir(intent)
        setContent {
            MaterialTheme {
                Surface { Navegacion() }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        recibir(intent)
    }

    override fun onDestroy() {
        obtenedorDeGoogle.desvincular(this)
        super.onDestroy()
    }

    /** Cada enlace va a su flujo por esquema, host exacto y path vacío (ADR 0008, C02-7). Lo demás se ignora. */
    private fun recibir(intent: Intent?) {
        val enlace = intent?.takeIf { it.action == Intent.ACTION_VIEW }?.dataString ?: return
        when {
            ClienteSupabase.esEnlaceDeVerificacion(enlace) -> {
                eventos.llegoUnEnlace = true // H-6: antes de procesarlo, para que el arranque no pida el aviso
                enlaces.value = enlace
            }
            ClienteSupabase.esEnlaceDeRecuperacion(enlace) -> {
                eventos.llegoUnEnlace = true
                enlacesDeRecuperacion.value = enlace
            }
        }
    }

    @Composable
    private fun Navegacion() {
        val navController = rememberNavController()
        // Al rechazar el aviso se crea otro RegistroViewModel: lo marcado en memoria se olvida (CA-9, AT-17).
        var generacion by rememberSaveable { mutableIntStateOf(0) }

        val registro: RegistroViewModel = viewModel(
            key = "registro-$generacion",
            factory = viewModelFactory {
                initializer { RegistroViewModel(registrarUsuario, reenviarVerificacion, confirmarCorreo, aceptarAviso, iniciarSesion) }
            },
        )
        val aviso: AvisoDePrivacidadViewModel = viewModel(
            factory = viewModelFactory {
                initializer { AvisoDePrivacidadViewModel(aceptarAviso, rechazarAviso, consultarAviso, obtenerSesionActual) }
            },
        )
        val acceso: AccesoViewModel = viewModel(
            factory = viewModelFactory { initializer { AccesoViewModel(iniciarSesion, obtenerSesionActual, cerrarSesion) } },
        )

        // C-02 · Cada visita a estas pantallas usa un ViewModel nuevo (lo escrito se olvida, CA-3). La generación
        // sobrevive a la rotación y forma parte de la clave con la que EventosDeCuenta recuerda lo ya atendido.
        var genInicio by rememberSaveable { mutableIntStateOf(0) }
        var genRecuperar by rememberSaveable { mutableIntStateOf(0) }
        var genNueva by rememberSaveable { mutableIntStateOf(0) }
        var genEnlace by rememberSaveable { mutableIntStateOf(0) }
        var tipoDeEnlace by rememberSaveable { mutableStateOf(TipoDeEnlace.VERIFICACION.name) }
        var correoDelEnlace by rememberSaveable { mutableStateOf<String?>(null) }
        var enlaceParaNueva by remember { mutableStateOf<String?>(null) } // con el código: solo en memoria
        // C-03 · Cada vez que se pide el perfil, ViewModels nuevos (lo llenado vive solo en memoria, §3.6).
        var genPerfil by rememberSaveable { mutableIntStateOf(0) }
        // C-05 · Cada vez que se pide la fecha, un ViewModel nuevo.
        var genFecha by rememberSaveable { mutableIntStateOf(0) }
        // R-31 · Última ruta ya atendida por `alVolverAInicio`. Sobrevive a la rotación y a la recreación.
        var rutaAtendida by rememberSaveable { mutableStateOf<String?>(null) }
        val alcance = rememberCoroutineScope()

        val inicioDeSesion: IniciarSesionViewModel = viewModel(
            key = "inicio-$genInicio",
            factory = viewModelFactory {
                initializer { IniciarSesionViewModel(iniciarSesionConCorreo, iniciarSesion, reenviarVerificacion) }
            },
        )
        val recuperar: RecuperarContrasenaViewModel = viewModel(
            key = "recuperar-$genRecuperar",
            factory = viewModelFactory {
                initializer { RecuperarContrasenaViewModel(pedirRecuperacion, inicioDeSesion.formulario.value.correo) }
            },
        )
        val nueva: NuevaContrasenaViewModel = viewModel(
            key = "nueva-$genNueva",
            factory = viewModelFactory {
                initializer { NuevaContrasenaViewModel(confirmarRecuperacion, restablecerContrasena, cerrarRecuperacionAbandonada) }
            },
        )
        val enlaceInvalido: EnlaceInvalidoViewModel = viewModel(
            key = "enlace-$genEnlace",
            factory = viewModelFactory {
                initializer { EnlaceInvalidoViewModel(TipoDeEnlace.valueOf(tipoDeEnlace), correoDelEnlace, reenviarVerificacion) }
            },
        )

        val tiposDePerfil: TiposDePerfilViewModel = viewModel(
            key = "tipos-$genPerfil",
            factory = viewModelFactory {
                initializer { TiposDePerfilViewModel(eventos.precargaDelPerfil?.tipos ?: setOf(TipoDePerfil.FAN)) }
            },
        )
        val fechaDeNacimiento: FechaDeNacimientoViewModel = viewModel(
            key = "fecha-$genFecha",
            factory = viewModelFactory { initializer { FechaDeNacimientoViewModel(registrarFecha, reloj) } },
        )
        val datosDePerfil: CrearPerfilViewModel = viewModel(
            key = "perfil-$genPerfil",
            factory = viewModelFactory {
                initializer {
                    CrearPerfilViewModel(
                        crearPerfil,
                        descargarFotoDePrecarga,
                        eventos.precargaDelPerfil ?: DatosDePerfilPrecargados("", "", setOf(TipoDePerfil.FAN), null),
                        reloj,
                    )
                }
            },
        )

        // NavController exige el hilo principal; tras una llamada suspendida se vuelve a él explícitamente.
        suspend fun NavHostController.irA(ruta: String) = withContext(Dispatchers.Main.immediate) {
            navigate(ruta) {
                popUpTo(RUTA_INICIO)
                launchSingleTop = true
            }
        }
        suspend fun mostrarAviso() {
            aviso.reiniciar()
            navController.irA(RUTA_AVISO)
        }
        /**
         * C-03 · Candado de CA-7 (P-2). Sin sesión no hace nada (`null`). Sin perfil abre «¿Cómo participas?»; sin red y
         * sin la marca, «Necesitas conexión». Con `LISTO` no navega: decide quien llama.
         * C-05 · Con perfil, el candado de D-1: sin fecha abre «Tu fecha de nacimiento» (devuelve `HAY_QUE_CREARLO`
         * para que quien llama no vaya a Inicio); sin red y sin la marca, «Necesitas conexión».
         */
        suspend fun comprobarPerfil(conocida: Sesion? = null): EstadoDelPerfil? {
            val sesion = conocida ?: obtenerSesionActual.ejecutar() ?: return null
            val estado = hayQueCrearElPerfil.ejecutar(sesion.usuarioId)
            when (estado) {
                EstadoDelPerfil.LISTO -> when (hayQuePedirLaFecha.ejecutar(sesion.usuarioId)) {
                    EstadoDeLaFecha.LISTA -> Unit
                    EstadoDeLaFecha.HAY_QUE_PEDIRLA -> {
                        withContext(Dispatchers.Main.immediate) { genFecha++ }
                        navController.irA(RUTA_FECHA_DE_NACIMIENTO)
                        return EstadoDelPerfil.HAY_QUE_CREARLO
                    }
                    EstadoDeLaFecha.SIN_CONEXION -> {
                        navController.irA(RUTA_PERFIL_SIN_CONEXION)
                        return EstadoDelPerfil.SIN_CONEXION
                    }
                }
                EstadoDelPerfil.HAY_QUE_CREARLO -> {
                    eventos.precargaDelPerfil = precargarPerfil.ejecutar(sesion)
                    withContext(Dispatchers.Main.immediate) { genPerfil++ }
                    navController.irA(RUTA_TIPOS_DE_PERFIL)
                }
                EstadoDelPerfil.SIN_CONEXION -> navController.irA(RUTA_PERFIL_SIN_CONEXION)
            }
            return estado
        }
        /**
         * R-31 · Cada vez que la cuenta vuelve a Inicio (Atrás en Cuenta activada, Verifica tu correo, Enlace inválido o
         * cualquier otra), con sesión se pasa otra vez por el candado de CA-7. Sin sesión no hace nada; sin red y sin la
         * marca, «Necesitas conexión». Espejo de `alVolverAInicio` en iOS (al cerrarse la hoja de Cuenta).
         * R-37 · El mismo orden que el arranque: primero el aviso (sin red no se bloquea, §3.6), luego el perfil.
         */
        suspend fun alVolverAInicio() {
            if (aviso.hayQuePedirlo(siFalla = false)) {
                mostrarAviso()
            } else {
                comprobarPerfil()
            }
        }
        /** `cerrarHoja` (C-02, Iniciar sesión y Nueva contraseña): vuelve al Inicio provisional (§3.6). */
        suspend fun trasIniciarSesion(sesion: Sesion, desdeRegistro: Boolean, cerrarHoja: Boolean = false) {
            if (aviso.hayQuePedirlo(siFalla = true)) {
                mostrarAviso()
            } else if (desdeRegistro) {
                eventos.sesionActivada = sesion
                navController.irA(RUTA_ACTIVADA)
            } else if (comprobarPerfil(sesion) == EstadoDelPerfil.LISTO && cerrarHoja) {
                // C-03 · CA-7: la misma consulta del perfil después de iniciar sesión (§3.8).
                navController.irA(RUTA_INICIO)
            }
        }
        /** C-03 · La única salida de los pasos del perfil (§3.8): cierra la sesión y vuelve a Bienvenida. */
        suspend fun cerrarSesionDesdeElPerfil() {
            acceso.cerrarSesion()
            generacion++
            genInicio++
            genPerfil++
            genFecha++
            eventos.precargaDelPerfil = null
            eventos.menorElegido = null
            aviso.reiniciar()
            navController.irA(RUTA_BIENVENIDA)
        }
        suspend fun irAIniciarSesion() {
            genInicio++
            navController.irA(RUTA_INICIAR_SESION)
        }
        suspend fun irAEnlaceInvalido(tipo: TipoDeEnlace, correo: String?) {
            tipoDeEnlace = tipo.name
            correoDelEnlace = correo
            genEnlace++
            navController.irA(RUTA_ENLACE_INVALIDO)
        }

        // H-5 · Cada estado se atiende una sola vez: se revisa al empezar y se marca al terminar, así una rotación que
        // interrumpe la atención la deja pendiente para la composición nueva.
        suspend fun atenderUnaVez(fuente: String, estado: Any, bloque: suspend () -> Unit) {
            if (!eventos.pendiente(fuente, estado)) return
            bloque()
            eventos.atendido(fuente, estado)
        }

        // App cerrada sin decidir o cuenta de SP-04 sin aviso: se vuelve a pedir. Sin red no se bloquea (§3.6, CP-164d).
        // H-6 · Si llegó un enlace del correo, no se pide aquí: lo consulta el flujo del enlace (CP-164e).
        LaunchedEffect(Unit) {
            atenderUnaVez(EventosDeCuenta.ARRANQUE, Unit) {
                preparacion.esperar() // C-02 · §3.6: la recuperación abandonada primero
                if (hayQuePedirElAvisoAlArrancar.ejecutar(llegoUnEnlace = { eventos.llegoUnEnlace })) {
                    mostrarAviso()
                } else if (!eventos.llegoUnEnlace) {
                    comprobarPerfil() // C-03 · CA-7: con sesión y aviso, sin perfil no se entra (§3.8)
                }
            }
        }

        // R-31 · Llegar a Inicio desde otra ruta. La ruta atendida se anota al terminar: si una rotación interrumpe la
        // consulta, la composición nueva la repite; el destino que se restaura al recrear (o el del arranque, sin ruta
        // anterior) no cuenta como volver a Inicio.
        LaunchedEffect(navController) {
            navController.currentBackStackEntryFlow.collect { entrada ->
                val ruta = entrada.destination.route
                if (ruta == RUTA_INICIO && rutaAtendida != null && rutaAtendida != RUTA_INICIO) alVolverAInicio()
                rutaAtendida = ruta
            }
        }

        val enlace by enlaces.collectAsState()
        LaunchedEffect(enlace) {
            val pendiente = enlace ?: return@LaunchedEffect
            enlaces.value = null
            preparacion.esperar()
            navController.irA(RUTA_VERIFICA)
            registro.confirmarEnlace(pendiente)
        }

        // C-02 · `rugbyapp://recuperar-contrasena?code=…`. Espera al arranque: si no, la recuperación abandonada de
        // antes podría cerrar la sesión recién canjeada.
        val enlaceDeRecuperacion by enlacesDeRecuperacion.collectAsState()
        LaunchedEffect(enlaceDeRecuperacion) {
            val pendiente = enlaceDeRecuperacion ?: return@LaunchedEffect
            enlacesDeRecuperacion.value = null
            preparacion.esperar()
            enlaceParaNueva = pendiente
            genNueva++
            navController.irA(RUTA_NUEVA_CONTRASENA)
        }
        LaunchedEffect(nueva) {
            val pendiente = enlaceParaNueva ?: return@LaunchedEffect
            enlaceParaNueva = null
            nueva.confirmarEnlace(pendiente)
        }

        val estadoDeInicio by inicioDeSesion.estado.collectAsState()
        LaunchedEffect(estadoDeInicio) {
            val actual = estadoDeInicio
            atenderUnaVez("${EventosDeCuenta.INICIO_DE_SESION}-$genInicio", actual) {
                (actual as? EstadoDeInicioDeSesion.ConSesion)?.let { trasIniciarSesion(it.sesion, desdeRegistro = false, cerrarHoja = true) }
            }
        }

        val estadoDeNueva by nueva.estado.collectAsState()
        LaunchedEffect(estadoDeNueva) {
            val actual = estadoDeNueva
            atenderUnaVez("${EventosDeCuenta.NUEVA_CONTRASENA}-$genNueva", actual) {
                when (actual) {
                    EstadoDeNuevaContrasena.EnlaceInvalido -> irAEnlaceInvalido(TipoDeEnlace.RECUPERACION, null)
                    is EstadoDeNuevaContrasena.Guardada -> trasIniciarSesion(actual.sesion, desdeRegistro = false, cerrarHoja = true)
                    EstadoDeNuevaContrasena.Abandonada -> irAIniciarSesion() // P-7: vuelve a Iniciar sesión
                    else -> Unit
                }
            }
        }

        val irARecuperar by enlaceInvalido.irARecuperar.collectAsState()
        LaunchedEffect(irARecuperar) {
            if (!irARecuperar) return@LaunchedEffect
            enlaceInvalido.yaSeFueARecuperar()
            genRecuperar++
            withContext(Dispatchers.Main.immediate) { navController.navigate(RUTA_RECUPERAR) }
        }

        val estadoDeRegistro by registro.estado.collectAsState()
        LaunchedEffect(estadoDeRegistro) {
            val actual = estadoDeRegistro
            atenderUnaVez(EventosDeCuenta.REGISTRO, actual) {
                when (actual) {
                    is EstadoDeRegistro.EnlaceEnviado -> withContext(Dispatchers.Main.immediate) {
                        if (navController.currentDestination?.route != RUTA_VERIFICA) navController.navigate(RUTA_VERIFICA)
                    }
                    is EstadoDeRegistro.SesionIniciada -> trasIniciarSesion(actual.sesion, desdeRegistro = true)
                    // C-02 · CA-8: Enlace inválido. Si la app se abrió desde el enlace no conoce el correo y lo pide.
                    is EstadoDeRegistro.Error -> if (actual.error == ErrorDeRegistro.EnlaceInvalido) {
                        irAEnlaceInvalido(TipoDeEnlace.VERIFICACION, registro.formulario.value.correo.trim().ifEmpty { null })
                    }
                    else -> Unit
                }
            }
        }

        val estadoDeAcceso by acceso.estado.collectAsState()
        LaunchedEffect(estadoDeAcceso) {
            val actual = estadoDeAcceso
            atenderUnaVez(EventosDeCuenta.ACCESO, actual) {
                when (actual) {
                    is EstadoDeAcceso.ConSesion -> trasIniciarSesion(actual.sesion, desdeRegistro = false)
                    // C-02 · CA-3: tras cerrar sesión vuelve a Bienvenida y se olvida lo escrito en memoria.
                    EstadoDeAcceso.SinSesion -> if (navController.currentDestination?.route == RUTA_ACCESO) {
                        generacion++
                        genInicio++
                        aviso.reiniciar()
                        navController.irA(RUTA_BIENVENIDA)
                    }
                    else -> Unit
                }
            }
        }

        val estadoDelAviso by aviso.estado.collectAsState()
        LaunchedEffect(estadoDelAviso) {
            val actual = estadoDelAviso
            atenderUnaVez(EventosDeCuenta.AVISO, actual) {
                when (actual) {
                    // C-03 · CA-7: el perfil se crea justo después de aceptar el aviso (§3.8). Si ya existe, a Inicio.
                    EstadoDelAviso.Aceptado -> if (comprobarPerfil() == EstadoDelPerfil.LISTO) navController.irA(RUTA_INICIO)
                    EstadoDelAviso.Rechazado -> {
                        // CA-9: sesión cerrada y nada guardado (o revocación registrada, H-6). Se vuelve a Bienvenida.
                        generacion++
                        aviso.reiniciar()
                        acceso.cargar()
                        navController.irA(RUTA_BIENVENIDA)
                    }
                    else -> Unit
                }
            }
        }

        // C-03 · Creado o ya existente (CA-9): «Mi perfil».
        val estadoDelPerfil by datosDePerfil.estado.collectAsState()
        LaunchedEffect(estadoDelPerfil) {
            val actual = estadoDelPerfil
            atenderUnaVez("${EventosDeCuenta.PERFIL}-$genPerfil", actual) {
                if (actual is EstadoDeCrearPerfil.Guardado) {
                    if (actual.perfil.fechaDeNacimiento == null) {
                        // C-05 · Ya existía (otro dispositivo, antes de C-05) y no tiene fecha: D-1 la pide.
                        withContext(Dispatchers.Main.immediate) { genFecha++ }
                        navController.irA(RUTA_FECHA_DE_NACIMIENTO)
                    } else {
                        eventos.perfilGuardado = actual.perfil
                        navController.irA(RUTA_MI_PERFIL)
                    }
                }
            }
        }

        // C-05 · Fecha guardada (o ya la tenía otro dispositivo): se vuelve a leer el perfil y se muestra «Mi perfil».
        val estadoDeLaFecha by fechaDeNacimiento.estado.collectAsState()
        LaunchedEffect(estadoDeLaFecha) {
            val actual = estadoDeLaFecha
            atenderUnaVez("${EventosDeCuenta.FECHA}-$genFecha", actual) {
                if (actual == EstadoDeFechaDeNacimiento.Guardada) {
                    val perfil = runCatching { obtenerPerfilPropio.ejecutar() }.getOrNull()
                    if (perfil?.fechaDeNacimiento != null) {
                        eventos.perfilGuardado = perfil
                        withContext(Dispatchers.Main.immediate) { genPerfil++ }
                        navController.irA(RUTA_MI_PERFIL)
                    } else if (comprobarPerfil() == EstadoDelPerfil.LISTO) {
                        navController.irA(RUTA_INICIO)
                    }
                }
            }
        }

        /** C-05 · Un menor de «Mis vínculos»: sin autorización, «Autoriza a <nombre>»; si no, su perfil. */
        fun abrirMenor(vinculo: Vinculo) {
            if (vinculo.rol != RolEnVinculo.SOY_TUTOR || vinculo.estado == EstadoDelVinculo.TERMINADO) return
            eventos.menorElegido = vinculo
            navController.navigate(
                if (vinculo.estado == EstadoDelVinculo.FALTA_AUTORIZACION) RUTA_AUTORIZAR_MENOR else RUTA_PERFIL_DEL_MENOR,
            ) { launchSingleTop = true }
        }

        NavHost(navController = navController, startDestination = RUTA_INICIO) {
            composable(RUTA_INICIO) {
                val viewModel: InicioViewModel = viewModel(
                    factory = viewModelFactory { initializer { InicioViewModel(obtenerModalidades) } }
                )
                Column(Modifier.fillMaxSize()) {
                    InicioScreen(viewModel, Modifier.weight(1f))
                    // SP-04 · P-6: botón «Cuenta» provisional. C-01: sin sesión abre Bienvenida (§3.6).
                    Button(
                        onClick = {
                            lifecycleScope.launch {
                                val ruta = if (obtenerSesionActual.ejecutar() != null) RUTA_ACCESO else RUTA_BIENVENIDA
                                withContext(Dispatchers.Main.immediate) { navController.navigate(ruta) }
                            }
                        },
                        modifier = Modifier.fillMaxWidth().padding(16.dp).defaultMinSize(minHeight = 48.dp),
                    ) { Text("Cuenta") }
                }
            }
            composable(RUTA_BIENVENIDA) {
                BienvenidaScreen(
                    crearCuenta = { navController.navigate(RUTA_REGISTRO) },
                    yaTengoCuenta = { genInicio++; navController.navigate(RUTA_INICIAR_SESION) }, // C-02 · cierra P-10 de C-01
                )
            }
            composable(RUTA_INICIAR_SESION) {
                IniciarSesionScreen(inicioDeSesion, olvideMiContrasena = { genRecuperar++; navController.navigate(RUTA_RECUPERAR) })
            }
            composable(RUTA_RECUPERAR) { RecuperarContrasenaScreen(recuperar) }
            composable(RUTA_NUEVA_CONTRASENA) { NuevaContrasenaScreen(nueva) }
            composable(RUTA_ENLACE_INVALIDO) { EnlaceInvalidoScreen(enlaceInvalido) }
            composable(RUTA_REGISTRO) { RegistroScreen(registro, urlDelAviso = BuildConfig.AVISO_DE_PRIVACIDAD_URL) }
            composable(RUTA_VERIFICA) { VerificaTuCorreoScreen(registro) }
            composable(RUTA_ACCESO) {
                // R-2 (PO 2026-12-15): con sesión, perfil y fecha, «Mi perfil» (y desde ahí Mis vínculos). Sin red o sin
                // fecha no se ofrece (los candados de CA-7 y D-1 siguen igual).
                val perfilDeLaCuenta by produceState<Perfil?>(null) {
                    value = runCatching { obtenerPerfilPropio.ejecutar() }.getOrNull()?.takeIf { it.fechaDeNacimiento != null }
                }
                Column(Modifier.fillMaxSize()) {
                    AccesoScreen(acceso, Modifier.weight(1f))
                    perfilDeLaCuenta?.let { perfil ->
                        OutlinedButton(
                            onClick = {
                                eventos.perfilGuardado = perfil
                                genPerfil++
                                navController.navigate(RUTA_MI_PERFIL) { launchSingleTop = true }
                            },
                            modifier = Modifier.fillMaxWidth().padding(16.dp).defaultMinSize(minHeight = 48.dp).testTag("acceso.miPerfil"),
                        ) { Text("Mi perfil") }
                    }
                }
            }
            composable(RUTA_AVISO) { AvisoDePrivacidadScreen(aviso, urlDelAviso = BuildConfig.AVISO_DE_PRIVACIDAD_URL) }
            composable(RUTA_ACTIVADA) {
                eventos.sesionActivada?.let {
                    CuentaActivadaScreen(it, crearMiPerfil = { // C-03 · el mismo camino que después del aviso (§3.8)
                        alcance.launch { if (comprobarPerfil() == EstadoDelPerfil.LISTO) navController.irA(RUTA_INICIO) }
                    })
                }
            }
            composable(RUTA_TIPOS_DE_PERFIL) {
                TiposDePerfilScreen(
                    tiposDePerfil,
                    continuar = {
                        datosDePerfil.cambiarTipos(tiposDePerfil.tipos.value)
                        navController.navigate(RUTA_DATOS_DE_PERFIL) { launchSingleTop = true }
                    },
                    cerrarSesion = { alcance.launch { cerrarSesionDesdeElPerfil() } },
                )
            }
            composable(RUTA_DATOS_DE_PERFIL) {
                CrearPerfilScreen(datosDePerfil, cerrarSesion = { alcance.launch { cerrarSesionDesdeElPerfil() } })
            }
            composable(RUTA_FECHA_DE_NACIMIENTO) {
                FechaDeNacimientoScreen(fechaDeNacimiento, cerrarSesion = { alcance.launch { cerrarSesionDesdeElPerfil() } })
            }
            composable(RUTA_MI_PERFIL) {
                eventos.perfilGuardado?.let { perfil ->
                    val miPerfil: MiPerfilViewModel = viewModel(
                        key = "miPerfil-$genPerfil",
                        factory = viewModelFactory {
                            initializer { MiPerfilViewModel(perfil, leerFotoDePerfil, reloj, obtenerEstadoDelMenor) }
                        },
                    )
                    MiPerfilScreen(
                        miPerfil,
                        continuar = { alcance.launch { navController.irA(RUTA_INICIO) } },
                        vincular = {
                            miPerfil.esAdulto?.let {
                                eventos.esAdulto = it
                                navController.navigate(RUTA_MIS_VINCULOS) { launchSingleTop = true }
                            }
                        },
                    )
                }
            }
            // C-05 · Tutela (§3.8). Cada visita a una pantalla es una entrada nueva con su propio ViewModel.
            composable(RUTA_MIS_VINCULOS) {
                val misVinculos: MisVinculosViewModel = viewModel(
                    factory = viewModelFactory {
                        initializer { MisVinculosViewModel(obtenerMisVinculos, obtenerEstadoDelMenor, eventos.esAdulto) }
                    },
                )
                MisVinculosScreen(
                    misVinculos,
                    tengoUnCodigo = { navController.navigate(RUTA_VINCULAR) { launchSingleTop = true } },
                    generarCodigo = { navController.navigate(RUTA_CODIGO_DE_VINCULO) { launchSingleTop = true } },
                    abrir = ::abrirMenor,
                )
            }
            composable(RUTA_CODIGO_DE_VINCULO) {
                val codigo: CodigoDeVinculoViewModel = viewModel(
                    factory = viewModelFactory { initializer { CodigoDeVinculoViewModel(generarCodigo, eventos.esAdulto) } },
                )
                CodigoDeVinculoScreen(codigo)
            }
            composable(RUTA_VINCULAR) {
                val vincular: VincularViewModel = viewModel(
                    factory = viewModelFactory { initializer { VincularViewModel(vincularTutor) } },
                )
                val estado by vincular.estado.collectAsState()
                // Después de vincular: el tutor va a autorizar al menor; el menor vuelve a «Mis vínculos».
                LaunchedEffect(estado) {
                    val vinculado = estado as? EstadoDeVincular.Vinculado ?: return@LaunchedEffect
                    navController.popBackStack()
                    val vinculo = vinculado.resultado.vinculo
                    if (vinculo.rol == RolEnVinculo.SOY_TUTOR) abrirMenor(vinculo)
                }
                VincularScreen(vincular)
            }
            composable(RUTA_AUTORIZAR_MENOR) {
                eventos.menorElegido?.let { menor ->
                    val autorizar: AutorizarMenorViewModel = viewModel(
                        factory = viewModelFactory { initializer { AutorizarMenorViewModel(menor, autorizarMenor) } },
                    )
                    val estado by autorizar.estado.collectAsState()
                    LaunchedEffect(estado) {
                        if (estado != EstadoDeAutorizarMenor.Autorizado) return@LaunchedEffect
                        eventos.menorElegido = menor.copy(estado = EstadoDelVinculo.AUTORIZADO)
                        navController.popBackStack()
                        navController.navigate(RUTA_PERFIL_DEL_MENOR) { launchSingleTop = true }
                    }
                    AutorizarMenorScreen(autorizar, urlDelAviso = BuildConfig.AVISO_DE_PRIVACIDAD_URL)
                }
            }
            composable(RUTA_PERFIL_DEL_MENOR) {
                eventos.menorElegido?.let { menor ->
                    val perfilDelMenor: PerfilDelMenorViewModel = viewModel(
                        factory = viewModelFactory {
                            initializer { PerfilDelMenorViewModel(menor, aprobarFotoDelMenor, leerFotoDelMenor, corregirFechaDelMenor, reloj) }
                        },
                    )
                    PerfilDelMenorScreen(perfilDelMenor)
                }
            }
            composable(RUTA_PERFIL_SIN_CONEXION) {
                PerfilSinConexionScreen(
                    reintentar = { alcance.launch { if (comprobarPerfil() == EstadoDelPerfil.LISTO) navController.irA(RUTA_INICIO) } },
                    cerrarSesion = { alcance.launch { cerrarSesionDesdeElPerfil() } },
                )
            }
        }
    }

    private companion object {
        const val RUTA_INICIO = "inicio"
        const val RUTA_ACCESO = "acceso"
        const val RUTA_BIENVENIDA = "bienvenida"
        const val RUTA_REGISTRO = "registro"
        const val RUTA_VERIFICA = "verifica"
        const val RUTA_AVISO = "aviso"
        const val RUTA_ACTIVADA = "activada"
        const val RUTA_TIPOS_DE_PERFIL = "tipos_de_perfil"
        const val RUTA_DATOS_DE_PERFIL = "datos_de_perfil"
        const val RUTA_MI_PERFIL = "mi_perfil"
        const val RUTA_PERFIL_SIN_CONEXION = "perfil_sin_conexion"
        const val RUTA_FECHA_DE_NACIMIENTO = "fecha_de_nacimiento"
        const val RUTA_MIS_VINCULOS = "mis_vinculos"
        const val RUTA_CODIGO_DE_VINCULO = "codigo_de_vinculo"
        const val RUTA_VINCULAR = "vincular"
        const val RUTA_AUTORIZAR_MENOR = "autorizar_menor"
        const val RUTA_PERFIL_DEL_MENOR = "perfil_del_menor"
        const val RUTA_INICIAR_SESION = "iniciar_sesion"
        const val RUTA_RECUPERAR = "recuperar"
        const val RUTA_NUEVA_CONTRASENA = "nueva_contrasena"
        const val RUTA_ENLACE_INVALIDO = "enlace_invalido"
    }
}
