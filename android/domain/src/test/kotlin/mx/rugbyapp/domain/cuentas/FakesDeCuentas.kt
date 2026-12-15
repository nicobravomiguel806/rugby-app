package mx.rugbyapp.domain.cuentas

import kotlin.coroutines.Continuation
import kotlin.coroutines.EmptyCoroutineContext
import kotlin.coroutines.startCoroutine

/**
 * SP-04 · Fakes de los puertos de Cuentas. Registran el orden de las llamadas y sus argumentos.
 * Espejo en iOS: ios/Packages/Domain/Tests/DomainTests/FakesDeCuentas.swift.
 */

/** Corre una función `suspend` sin kotlinx-coroutines (:domain no depende de nada). Los fakes nunca suspenden. */
fun <T> correr(bloque: suspend () -> T): T {
    var resultado: Result<T>? = null
    bloque.startCoroutine(Continuation(EmptyCoroutineContext) { resultado = it })
    return checkNotNull(resultado) { "El bloque quedó suspendido" }.getOrThrow()
}

class Bitacora {
    val llamadas = mutableListOf<String>()
    fun anotar(llamada: String) { llamadas += llamada }
}

class GeneradorFalso(private val valor: String, private val bitacora: Bitacora) : GeneradorDeNonce {
    override fun generar(): String { bitacora.anotar("generar"); return valor }
}

/** Hash falso: no es SHA-256, solo deja ver qué valor llegó a cada puerto. */
class HashFalso(private val bitacora: Bitacora) : HashDeNonce {
    override fun sha256Hex(nonce: String): String { bitacora.anotar("hash($nonce)"); return "hash($nonce)" }
}

class ObtenedorFalso(private val resultado: Result<CredencialNativa>, private val bitacora: Bitacora) : ObtenedorDeCredencial {
    override suspend fun obtener(p: ProveedorDeIdentidad, nonceHasheado: String): CredencialNativa {
        bitacora.anotar("obtener(${p.name.lowercase()},$nonceHasheado)")
        return resultado.getOrThrow()
    }
}

class RepositorioFalso(private val bitacora: Bitacora, guardada: Sesion? = null) : RepositorioDeSesion {
    var resultadoDeInicio: Result<Sesion> = Result.success(Sesion("u-1", "a@b.mx"))
    var errorAlBorrar: ErrorDeAutenticacion? = null
    var errorAlRevocar: ErrorDeAutenticacion? = null
    var guardada: Sesion? = guardada
        private set
    var credencialRecibida: CredencialNativa? = null
        private set
    var nonceRecibido: String? = null
        private set
    // C-02 · Lo que llegó al inicio con correo.
    var correoRecibido: String? = null
        private set
    var contrasenaRecibida: String? = null
        private set

    override suspend fun iniciarSesion(c: CredencialNativa, nonce: String): Sesion {
        bitacora.anotar("iniciarSesion($nonce)")
        credencialRecibida = c
        nonceRecibido = nonce
        return resultadoDeInicio.getOrThrow().also { guardada = it }
    }

    override suspend fun iniciarSesion(correo: String, contrasena: String): Sesion {
        bitacora.anotar("iniciarSesionConCorreo")
        correoRecibido = correo
        contrasenaRecibida = contrasena
        return resultadoDeInicio.getOrThrow().also { guardada = it }
    }

    override suspend fun sesionActual(): Sesion? { bitacora.anotar("sesionActual"); return guardada }

    override suspend fun borrarSesionLocal() {
        bitacora.anotar("borrarSesionLocal")
        errorAlBorrar?.let { throw it }
        guardada = null
    }

    override suspend fun revocarSesionEnServidor() {
        bitacora.anotar("revocarSesionEnServidor")
        errorAlRevocar?.let { throw it }
    }
}

// C-02 · Fake de la recuperación de contraseña.

class RepositorioDeRecuperacionFalso(
    val bitacora: Bitacora = Bitacora(),
    /** Correos con cuenta. El repositorio responde igual exista o no (AT-11): solo cambia `enviadosAConocidos`. */
    var conocidos: Set<String> = emptySet(),
    enCurso: Boolean = false,
) : RepositorioDeRecuperacion {
    var errorAlEnviar: ErrorDeRecuperacion? = null
    var errorAlConfirmar: ErrorDeRecuperacion? = null
    var errorAlCambiar: ErrorDeRecuperacion? = null
    var errorAlCerrarOtras: ErrorDeRecuperacion? = null
    var sesionAlConfirmar = Sesion("u-1", "daniela@ejemplo.mx")
    var enCurso: Boolean = enCurso
        private set
    val enviados = mutableListOf<String>()
    val enviadosAConocidos = mutableListOf<String>()
    val enlacesRecibidos = mutableListOf<String>()
    val contrasenasRecibidas = mutableListOf<String>()

    override suspend fun enviarEnlace(correo: String) {
        bitacora.anotar("enviarEnlace")
        enviados += correo
        if (correo in conocidos) enviadosAConocidos += correo
        errorAlEnviar?.let { throw it }
    }

    override suspend fun confirmarEnlace(enlace: String): Sesion {
        bitacora.anotar("confirmarEnlace")
        enlacesRecibidos += enlace
        errorAlConfirmar?.let { throw it }
        enCurso = true
        return sesionAlConfirmar
    }

    override suspend fun cambiarContrasena(nueva: String) {
        bitacora.anotar("cambiarContrasena")
        contrasenasRecibidas += nueva
        errorAlCambiar?.let { throw it }
    }

    override suspend fun cerrarOtrasSesiones() {
        bitacora.anotar("cerrarOtrasSesiones")
        errorAlCerrarOtras?.let { throw it }
    }

    override suspend fun recuperacionEnCurso(): Boolean = enCurso

    override suspend fun terminarRecuperacion() {
        bitacora.anotar("terminarRecuperacion")
        enCurso = false
    }
}

/** Arma `CerrarSesionUseCase` como lo compone App. */
fun cerrarSesion(sesiones: RepositorioFalso) = CerrarSesionUseCase(sesiones)

// C-01 · Fakes de RepositorioDeRegistro y RepositorioDeConsentimiento. Cuentan las llamadas y guardan lo recibido.

class RepositorioDeRegistroFalso : RepositorioDeRegistro {
    var errorAlRegistrar: ErrorDeRegistro? = null
    var errorAlConfirmar: ErrorDeRegistro? = null
    var sesionAlConfirmar = Sesion("u-1", "daniela@ejemplo.mx", nombre = "Daniela")
    val registrados = mutableListOf<DatosDeRegistro>()
    val reenvios = mutableListOf<String>()
    val enlacesRecibidos = mutableListOf<String>()

    override suspend fun registrar(datos: DatosDeRegistro): ResultadoDeRegistro {
        registrados += datos
        errorAlRegistrar?.let { throw it }
        return ResultadoDeRegistro.EnlaceEnviado(datos.correo)
    }

    override suspend fun reenviarVerificacion(correo: String) {
        reenvios += correo
        errorAlRegistrar?.let { throw it }
    }

    override suspend fun confirmarCorreo(enlace: String): Sesion {
        enlacesRecibidos += enlace
        errorAlConfirmar?.let { throw it }
        return sesionAlConfirmar
    }
}

class RepositorioDeConsentimientoFalso(
    aceptadas: Set<String> = emptySet(),
    private val bitacora: Bitacora? = null,
) : RepositorioDeConsentimiento {
    var errorAlAceptar: ErrorDeConsentimiento? = null
    var errorAlConsultar: ErrorDeConsentimiento? = null
    var errorAlRevocar: ErrorDeConsentimiento? = null
    /** H-6 · Se ejecuta durante la consulta, antes de responder (p. ej., llega el enlace del correo a media consulta). */
    var alConsultar: (() -> Unit)? = null
    /** Versiones del aviso que el "servidor" tiene aceptadas (estado vigente). */
    val aceptadas = aceptadas.toMutableSet()
    val llamadasAAceptar = mutableListOf<Pair<String, Set<FinalidadSecundaria>>>()
    val versionesConsultadas = mutableListOf<String>()
    val revocaciones = mutableListOf<String>()

    override suspend fun revocarAviso(version: String) {
        bitacora?.anotar("revocarAviso")
        revocaciones += version
        errorAlRevocar?.let { throw it }
        aceptadas -= version
    }

    override suspend fun aceptarAviso(version: String, finalidades: Set<FinalidadSecundaria>) {
        llamadasAAceptar += version to finalidades
        errorAlAceptar?.let { throw it }
        aceptadas += version
    }

    override suspend fun avisoAceptado(version: String): Boolean {
        bitacora?.anotar("avisoAceptado")
        versionesConsultadas += version
        alConsultar?.invoke()
        errorAlConsultar?.let { throw it }
        return version in aceptadas
    }
}

// C-03 · Fakes del perfil. El repositorio simula el servidor: un solo perfil por cuenta, la RPC es idempotente
// (`creado = false` si ya existía) y no deja borrar la foto que usa el perfil (`avatars_baja`).

class RepositorioDePerfilFalso(
    val bitacora: Bitacora = Bitacora(),
    private val usuarioId: String = "u-1",
    guardado: Perfil? = null,
) : RepositorioDePerfil {
    /** El perfil guardado en el "servidor". */
    var guardado: Perfil? = guardado
    /** Fotos que existen en el bucket. */
    val fotos = mutableSetOf<String>().apply { guardado?.rutaDeFoto?.let { add(it) } }
    var errorAlConsultar: ErrorDePerfil? = null
    var errorAlSubir: ErrorDePerfil? = null
    var errorAlCrear: ErrorDePerfil? = null
    /** Respuesta perdida: el servidor guarda, pero la llamada lanza este error. */
    var errorTrasGuardar: ErrorDePerfil? = null
    var errorAlBorrar: ErrorDePerfil? = null
    /** Otro dispositivo crea este perfil justo antes de que llegue la RPC (carrera, CP-174b). */
    var otroDispositivoGanaConPerfil: Perfil? = null
    private var contador = 0
    val datosRecibidos = mutableListOf<DatosDePerfilNormalizados>()
    val rutasRecibidas = mutableListOf<String?>()
    val fotosSubidas = mutableListOf<FotoProcesada>()
    val borradas = mutableListOf<String>()

    override suspend fun perfilPropio(): Perfil? {
        bitacora.anotar("perfilPropio")
        errorAlConsultar?.let { throw it }
        return guardado
    }

    override suspend fun subirFoto(foto: FotoProcesada): String {
        bitacora.anotar("subirFoto")
        errorAlSubir?.let { throw it }
        contador += 1
        val ruta = "$usuarioId/foto-$contador.jpg"
        fotos += ruta
        fotosSubidas += foto
        return ruta
    }

    override suspend fun crearPerfil(datos: DatosDePerfilNormalizados, rutaDeFoto: String?): PerfilGuardado {
        bitacora.anotar("crearPerfil")
        datosRecibidos += datos
        rutasRecibidas += rutaDeFoto
        val otro = otroDispositivoGanaConPerfil
        if (otro != null && guardado == null) {
            guardado = otro
            otro.rutaDeFoto?.let { fotos += it }
        }
        errorAlCrear?.let { throw it }
        val existente = guardado
        val resultado = if (existente != null) {
            PerfilGuardado(existente, creado = false)
        } else {
            val nuevo = Perfil(usuarioId, datos.nombre, datos.apellidos, datos.tipos, rutaDeFoto, datos.fechaDeNacimiento)
            guardado = nuevo
            PerfilGuardado(nuevo, creado = true)
        }
        errorTrasGuardar?.let { throw it }
        return resultado
    }

    override suspend fun borrarFoto(ruta: String) {
        bitacora.anotar("borrarFoto($ruta)")
        borradas += ruta
        errorAlBorrar?.let { throw it }
        // `avatars_baja`: la foto del perfil no se borra (0 filas, sin error).
        if (ruta != guardado?.rutaDeFoto) fotos -= ruta
    }

    // C-05 · `registrar_fecha_de_nacimiento`: una sola vez; la misma fecha otra vez no cambia nada (CP-222d).
    var errorAlRegistrarFecha: ErrorDePerfil? = null
    /** Respuesta perdida: el servidor guarda la fecha, pero la llamada lanza este error. */
    var errorTrasRegistrarFecha: ErrorDePerfil? = null
    val fechasRecibidas = mutableListOf<FechaCivil>()

    override suspend fun registrarFechaDeNacimiento(fecha: FechaCivil) {
        bitacora.anotar("registrarFecha($fecha)")
        errorAlRegistrarFecha?.let { throw it }
        fechasRecibidas += fecha
        val actual = guardado ?: throw ErrorDePerfil.Desconocido
        val ya = actual.fechaDeNacimiento
        if (ya != null) {
            if (ya != fecha) throw ErrorDePerfil.FechaYaRegistrada
        } else {
            guardado = actual.copy(fechaDeNacimiento = fecha)
        }
        errorTrasRegistrarFecha?.let { throw it }
    }
}

/** Procesador falso: no toca bytes reales, solo deja ver que la foto pasó por él. */
class ProcesadorDeFotoFalso(
    private val bitacora: Bitacora = Bitacora(),
    private val error: ErrorDePerfil? = null,
) : ProcesadorDeFoto {
    override fun procesar(foto: FotoOriginal): FotoProcesada {
        bitacora.anotar("procesar")
        error?.let { throw it }
        return FotoProcesada(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), foto.bytes.size.toByte()))
    }
}

class MarcaDePerfilFalsa(usuarioId: String? = null, private val bitacora: Bitacora? = null) : MarcaDePerfilConfirmado {
    var usuarioId: String? = usuarioId
        private set

    override suspend fun guardar(usuarioId: String) {
        bitacora?.anotar("guardarMarca")
        this.usuarioId = usuarioId
    }

    override suspend fun existe(usuarioId: String) = this.usuarioId == usuarioId

    override suspend fun borrar() {
        bitacora?.anotar("borrarMarca")
        usuarioId = null
    }
}

/** Bytes mínimos con la firma de cada formato (solo para Domain: no son imágenes completas). */
object BytesDePrueba {
    val jpeg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0xE0.toByte(), 0x00, 0x10)
    val png = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00)
    val heic = byteArrayOf(0x00, 0x00, 0x00, 0x18) + "ftypheic".toByteArray(Charsets.US_ASCII) + byteArrayOf(0x00, 0x00)
    val gif = "GIF89a".toByteArray(Charsets.US_ASCII) + byteArrayOf(0x01, 0x00)
    val webp = "RIFF".toByteArray(Charsets.US_ASCII) + byteArrayOf(0x24, 0x00, 0x00, 0x00) + "WEBPVP8 ".toByteArray(Charsets.US_ASCII)

    /** Un JPEG de `tamano` bytes (firma JPEG y relleno). */
    fun jpeg(tamano: Int): ByteArray = jpeg + ByteArray(tamano - jpeg.size)
}
