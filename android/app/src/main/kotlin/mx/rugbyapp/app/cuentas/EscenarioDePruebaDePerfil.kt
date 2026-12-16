package mx.rugbyapp.app.cuentas

import java.lang.reflect.InvocationTargetException
import java.lang.reflect.Proxy
import kotlin.coroutines.Continuation
import kotlin.coroutines.intrinsics.COROUTINE_SUSPENDED
import kotlin.coroutines.intrinsics.intercepted
import kotlinx.coroutines.delay
import mx.rugbyapp.app.BuildConfig
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import mx.rugbyapp.domain.cuentas.CodigoDeVinculo
import mx.rugbyapp.domain.cuentas.CodigoGenerado
import mx.rugbyapp.domain.cuentas.CredencialNativa
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.RelojCivil
import mx.rugbyapp.domain.cuentas.RepositorioDeTutela
import mx.rugbyapp.domain.cuentas.ResultadoDeVincular
import mx.rugbyapp.domain.cuentas.RolEnVinculo
import mx.rugbyapp.domain.cuentas.Vinculo
import mx.rugbyapp.domain.cuentas.DatosDePerfilNormalizados
import mx.rugbyapp.domain.cuentas.DatosDeRegistro
import mx.rugbyapp.domain.cuentas.DescargadorDeFotoDePrecarga
import mx.rugbyapp.domain.cuentas.ErrorDeAutenticacion
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.ErrorDeRegistro
import mx.rugbyapp.domain.cuentas.FinalidadSecundaria
import mx.rugbyapp.domain.cuentas.FotoOriginal
import mx.rugbyapp.domain.cuentas.FotoProcesada
import mx.rugbyapp.domain.cuentas.LectorDeFotoDePerfil
import mx.rugbyapp.domain.cuentas.MarcaDePerfilConfirmado
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.PerfilGuardado
import mx.rugbyapp.domain.cuentas.RepositorioDeConsentimiento
import mx.rugbyapp.domain.cuentas.RepositorioDePerfil
import mx.rugbyapp.domain.cuentas.RepositorioDeRegistro
import mx.rugbyapp.domain.cuentas.RepositorioDeSesion
import mx.rugbyapp.domain.cuentas.ResultadoDeRegistro
import mx.rugbyapp.domain.cuentas.Sesion
import mx.rugbyapp.domain.cuentas.TipoDePerfil

/**
 * C-03 · CP-177 (UI): escenario de fakes para las pruebas instrumentadas del candado de CA-7, sin red real. Solo actúa en
 * Debug y solo mientras una prueba lo pone en [actual] (`CrearPerfilTest`); en Release, [conEscenario] devuelve la
 * implementación real tal cual. Como los singletons de Hilt viven todo el proceso (y otras pruebas ya los crearon), los
 * puertos se envuelven en un proxy que decide en cada llamada. Espejo en iOS: RugbyApp/Cuentas/EscenarioDePruebaDePerfil.swift.
 *
 * Escenarios: `sinPerfil`, `conPerfil`, `sinRed`, `sinRedConMarca`, `avisoPendiente` y `registroConCorreo` (R-31: sin
 * sesión al arrancar, aviso aceptado en el formulario y sin perfil; el enlace del correo `rugbyapp://auth-callback?code=…`
 * abre la sesión). En todos, un enlace con error es Enlace inválido.
 * C-05 · `conPerfil` ya tiene fecha de nacimiento (adulto). `conPerfilSinFecha`: perfil de antes de C-05 (pide la fecha,
 * D-1). `menorSinFecha`: igual, pero el servidor del escenario guarda la fecha de un menor de 15 sin importar la elegida
 * (las pruebas de UI no manejan el selector de fecha). La tutela y el reloj del escenario responden sin red real.
 */
class EscenarioDePruebaDePerfil(nombre: String) {
    private val usuario = Sesion("u-escenario", "daniela@ejemplo.mx", "Daniela Pérez", nombreDePila = "Daniela", apellidos = "Pérez López")
    val reloj: RelojCivil = RelojCivil {
        val hoy = LocalDate.now(ZoneId.of("America/Mexico_City"))
        FechaCivil(hoy.year, hoy.monthValue, hoy.dayOfMonth)
    }
    private val existente = Perfil(
        usuario.usuarioId, "Daniela", "Pérez López", setOf(TipoDePerfil.FAN), null,
        if (nombre == "conPerfil") FechaCivil(1990, 5, 10) else null,
    )

    private val sesionDeEscenario = SesionDeEscenario(if (nombre == "registroConCorreo") null else usuario)
    val sesion: RepositorioDeSesion = sesionDeEscenario
    val registro: RepositorioDeRegistro = RegistroDeEscenario(sesionDeEscenario, usuario)
    val consentimiento: RepositorioDeConsentimiento = ConsentimientoDeEscenario(aceptado = nombre != "avisoPendiente")
    val perfil = PerfilDeEscenario(
        if (nombre in setOf("conPerfil", "conPerfilSinFecha", "menorSinFecha")) existente else null,
        sinRed = nombre.startsWith("sinRed"),
        fechaQueGuardaElServidor = if (nombre == "menorSinFecha") reloj.hoyEnMexico().let { FechaCivil(it.anio - 15, it.mes, minOf(it.dia, 28)) } else null,
    )
    val tutela: RepositorioDeTutela = TutelaDeEscenario()
    val marca: MarcaDePerfilConfirmado = MarcaDeEscenario(if (nombre == "sinRedConMarca") usuario.usuarioId else null)
    val descargador: DescargadorDeFotoDePrecarga = object : DescargadorDeFotoDePrecarga {
        override suspend fun descargar(url: String): FotoOriginal = throw ErrorDePerfil.SinConexion
    }

    companion object {
        @Volatile var actual: EscenarioDePruebaDePerfil? = null

        /** En Debug, cada llamada va al escenario si hay uno activo; si no, a [real]. En Release, [real] sin envolver. */
        inline fun <reified T : Any> conEscenario(real: T, crossinline elegir: (EscenarioDePruebaDePerfil) -> T): T {
            if (!BuildConfig.DEBUG) return real
            return Proxy.newProxyInstance(T::class.java.classLoader, arrayOf(T::class.java)) { _, metodo, argumentos ->
                val destino = actual?.let(elegir) ?: real
                try {
                    metodo.invoke(destino, *(argumentos ?: emptyArray()))
                } catch (e: InvocationTargetException) {
                    // R-31 · Un `suspend` que lanza antes de suspender (p. ej. el canje real de un enlace con error) no
                    // puede relanzarse aquí: el proxy envolvería la excepción en UndeclaredThrowableException. Se
                    // entrega por la continuación, como si hubiera suspendido.
                    val continuacion = argumentos?.lastOrNull() as? Continuation<*> ?: throw e.targetException
                    @Suppress("UNCHECKED_CAST")
                    (continuacion as Continuation<Any?>).intercepted().resumeWith(Result.failure(e.targetException))
                    COROUTINE_SUSPENDED
                }
            } as T
        }
    }
}

private class SesionDeEscenario(@Volatile private var guardada: Sesion?) : RepositorioDeSesion {
    fun abrir(sesion: Sesion) { guardada = sesion }
    override suspend fun iniciarSesion(c: CredencialNativa, nonce: String): Sesion = throw ErrorDeAutenticacion.SinConexion
    override suspend fun iniciarSesion(correo: String, contrasena: String): Sesion = throw ErrorDeAutenticacion.SinConexion
    override suspend fun sesionActual() = guardada
    override suspend fun borrarSesionLocal() { guardada = null }
    override suspend fun revocarSesionEnServidor() {}
}

/** R-31 · El canje del enlace del correo: con `code` abre la sesión del escenario; con error (o sin `code`), Enlace inválido. */
private class RegistroDeEscenario(private val sesion: SesionDeEscenario, private val usuario: Sesion) : RepositorioDeRegistro {
    override suspend fun registrar(datos: DatosDeRegistro) = ResultadoDeRegistro.EnlaceEnviado(datos.correo)
    override suspend fun reenviarVerificacion(correo: String) {}
    override suspend fun confirmarCorreo(enlace: String): Sesion {
        // Como el canje real (espejo de iOS). Además, lanzar después de suspender evita que el proxy de [conEscenario]
        // envuelva el error en UndeclaredThrowableException.
        delay(1_000)
        if (!enlace.contains("code=") || enlace.contains("error")) throw ErrorDeRegistro.EnlaceInvalido
        sesion.abrir(usuario)
        return usuario
    }
}

private class ConsentimientoDeEscenario(@Volatile private var aceptado: Boolean) : RepositorioDeConsentimiento {
    override suspend fun aceptarAviso(version: String, finalidades: Set<FinalidadSecundaria>) { aceptado = true }
    override suspend fun avisoAceptado(version: String) = aceptado
    override suspend fun revocarAviso(version: String) { aceptado = false }
}

class PerfilDeEscenario(
    @Volatile private var existente: Perfil?,
    private val sinRed: Boolean,
    private val fechaQueGuardaElServidor: FechaCivil? = null,
) : RepositorioDePerfil, LectorDeFotoDePerfil {
    override suspend fun perfilPropio(): Perfil? = if (sinRed) throw ErrorDePerfil.SinConexion else existente
    override suspend fun subirFoto(foto: FotoProcesada) = "u-escenario/foto.jpg"
    override suspend fun crearPerfil(datos: DatosDePerfilNormalizados, rutaDeFoto: String?): PerfilGuardado {
        existente?.let { return PerfilGuardado(it, creado = false) }
        val nuevo = Perfil("u-escenario", datos.nombre, datos.apellidos, datos.tipos, rutaDeFoto, datos.fechaDeNacimiento)
        existente = nuevo
        return PerfilGuardado(nuevo, creado = true)
    }
    override suspend fun borrarFoto(ruta: String) {}
    override suspend fun leer(ruta: String): ByteArray = throw ErrorDePerfil.SinConexion
    override suspend fun registrarFechaDeNacimiento(fecha: FechaCivil) {
        if (sinRed) throw ErrorDePerfil.SinConexion
        existente = existente?.copy(fechaDeNacimiento = fechaQueGuardaElServidor ?: fecha)
    }
}

/** C-05 · Tutela sin red real: sin vínculos, un código fijo que vence en 48 h y cualquier código válido vincula a un menor. */
private class TutelaDeEscenario : RepositorioDeTutela {
    override suspend fun generarCodigo() = CodigoGenerado(CodigoDeVinculo.desde("K7M2QX"), Instant.now().plusSeconds(48 * 3600))
    override suspend fun vincular(codigo: CodigoDeVinculo): ResultadoDeVincular = ResultadoDeVincular.Vinculados(
        Vinculo("m-escenario", "Mateo", "Ruiz", RolEnVinculo.SOY_TUTOR, EstadoDelVinculo.FALTA_AUTORIZACION, FechaCivil(2011, 6, 1)),
    )
    override suspend fun autorizar(menorId: String, versionDelAviso: String) = true
    override suspend fun misVinculos(): List<Vinculo> = emptyList()
    override suspend fun corregirFecha(menorId: String, fecha: FechaCivil) {}
    override suspend fun rutaDeFotoDelMenor(menorId: String): String? = null
    override suspend fun aprobarFoto(menorId: String, ruta: String) {}
}

private class MarcaDeEscenario(@Volatile private var usuarioId: String?) : MarcaDePerfilConfirmado {
    override suspend fun guardar(usuarioId: String) { this.usuarioId = usuarioId }
    override suspend fun existe(usuarioId: String) = this.usuarioId == usuarioId
    override suspend fun borrar() { usuarioId = null }
}
