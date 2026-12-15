import Foundation
@testable import Domain

// SP-04 · Fakes de los puertos de Cuentas. Registran el orden de las llamadas y sus argumentos.
// Espejo en Android: domain/src/test/.../cuentas/FakesDeCuentas.kt.

final class Bitacora: @unchecked Sendable {
    private let candado = NSLock()
    private var _llamadas: [String] = []
    var llamadas: [String] { candado.lock(); defer { candado.unlock() }; return _llamadas }
    func anotar(_ llamada: String) { candado.lock(); _llamadas.append(llamada); candado.unlock() }
}

struct GeneradorFalso: GeneradorDeNonce {
    let valor: String
    let bitacora: Bitacora
    func generar() -> String { bitacora.anotar("generar"); return valor }
}

/// Hash falso: no es SHA-256, solo deja ver qué valor llegó a cada puerto.
struct HashFalso: HashDeNonce {
    let bitacora: Bitacora
    func sha256Hex(_ nonce: String) -> String { bitacora.anotar("hash(\(nonce))"); return "hash(\(nonce))" }
}

struct ObtenedorFalso: ObtenedorDeCredencial {
    let resultado: Result<CredencialNativa, ErrorDeAutenticacion>
    let bitacora: Bitacora
    func obtener(_ proveedor: ProveedorDeIdentidad, nonceHasheado: String) async throws -> CredencialNativa {
        bitacora.anotar("obtener(\(proveedor),\(nonceHasheado))")
        return try resultado.get()
    }
}

final class RepositorioFalso: RepositorioDeSesion, @unchecked Sendable {
    let bitacora: Bitacora
    var resultadoDeInicio: Result<Sesion, ErrorDeAutenticacion> = .success(Sesion(usuarioId: "u-1", correo: "a@b.mx"))
    var errorAlBorrar: ErrorDeAutenticacion?
    var errorAlRevocar: ErrorDeAutenticacion?
    private(set) var guardada: Sesion?
    private(set) var credencialRecibida: CredencialNativa?
    private(set) var nonceRecibido: String?
    // C-02 · Lo que llegó al inicio con correo.
    private(set) var correoRecibido: String?
    private(set) var contrasenaRecibida: String?

    init(bitacora: Bitacora, guardada: Sesion? = nil) {
        self.bitacora = bitacora
        self.guardada = guardada
    }

    func iniciarSesion(con credencial: CredencialNativa, nonce: String) async throws -> Sesion {
        bitacora.anotar("iniciarSesion(\(nonce))")
        credencialRecibida = credencial
        nonceRecibido = nonce
        let sesion = try resultadoDeInicio.get()
        guardada = sesion
        return sesion
    }

    func iniciarSesion(correo: String, contrasena: String) async throws -> Sesion {
        bitacora.anotar("iniciarSesionConCorreo")
        correoRecibido = correo
        contrasenaRecibida = contrasena
        let sesion = try resultadoDeInicio.get()
        guardada = sesion
        return sesion
    }

    func sesionActual() async -> Sesion? {
        bitacora.anotar("sesionActual")
        return guardada
    }

    func borrarSesionLocal() async throws {
        bitacora.anotar("borrarSesionLocal")
        if let errorAlBorrar { throw errorAlBorrar }
        guardada = nil
    }

    func revocarSesionEnServidor() async throws {
        bitacora.anotar("revocarSesionEnServidor")
        if let errorAlRevocar { throw errorAlRevocar }
    }
}

// C-02 · Fake de la recuperación de contraseña.

final class RepositorioDeRecuperacionFalso: RepositorioDeRecuperacion, @unchecked Sendable {
    private let candado = NSLock()
    let bitacora: Bitacora
    /// Correos con cuenta. El repositorio responde igual exista o no (AT-11): solo cambia `enviadosAConocidos`.
    var conocidos: Set<String>
    var errorAlEnviar: ErrorDeRecuperacion?
    var errorAlConfirmar: ErrorDeRecuperacion?
    var errorAlCambiar: ErrorDeRecuperacion?
    var errorAlCerrarOtras: ErrorDeRecuperacion?
    var sesionAlConfirmar = Sesion(usuarioId: "u-1", correo: "daniela@ejemplo.mx")
    private(set) var enCurso: Bool
    private(set) var enviados: [String] = []
    private(set) var enviadosAConocidos: [String] = []
    private(set) var enlacesRecibidos: [String] = []
    private(set) var contrasenasRecibidas: [String] = []

    init(bitacora: Bitacora = Bitacora(), conocidos: Set<String> = [], enCurso: Bool = false) {
        self.bitacora = bitacora
        self.conocidos = conocidos
        self.enCurso = enCurso
    }

    func enviarEnlace(correo: String) async throws {
        bitacora.anotar("enviarEnlace")
        candado.withLock {
            enviados.append(correo)
            if conocidos.contains(correo) { enviadosAConocidos.append(correo) }
        }
        if let errorAlEnviar { throw errorAlEnviar }
    }

    func confirmarEnlace(enlace: String) async throws -> Sesion {
        bitacora.anotar("confirmarEnlace")
        candado.withLock { enlacesRecibidos.append(enlace) }
        if let errorAlConfirmar { throw errorAlConfirmar }
        candado.withLock { enCurso = true }
        return sesionAlConfirmar
    }

    func cambiarContrasena(nueva: String) async throws {
        bitacora.anotar("cambiarContrasena")
        candado.withLock { contrasenasRecibidas.append(nueva) }
        if let errorAlCambiar { throw errorAlCambiar }
    }

    func cerrarOtrasSesiones() async throws {
        bitacora.anotar("cerrarOtrasSesiones")
        if let errorAlCerrarOtras { throw errorAlCerrarOtras }
    }

    func recuperacionEnCurso() async -> Bool {
        candado.withLock { enCurso }
    }

    func terminarRecuperacion() async throws {
        bitacora.anotar("terminarRecuperacion")
        candado.withLock { enCurso = false }
    }
}

/// Arma `CerrarSesionUseCase` como lo compone App.
func cerrarSesion(_ sesiones: RepositorioFalso) -> CerrarSesionUseCase {
    CerrarSesionUseCase(repositorio: sesiones)
}

// C-01 · Fakes de RepositorioDeRegistro y RepositorioDeConsentimiento. Cuentan las llamadas y guardan lo recibido.

final class RepositorioDeRegistroFalso: RepositorioDeRegistro, @unchecked Sendable {
    private let candado = NSLock()
    var errorAlRegistrar: ErrorDeRegistro?
    var errorAlConfirmar: ErrorDeRegistro?
    var sesionAlConfirmar = Sesion(usuarioId: "u-1", correo: "daniela@ejemplo.mx", nombre: "Daniela")
    private(set) var registrados: [DatosDeRegistro] = []
    private(set) var reenvios: [String] = []
    private(set) var enlacesRecibidos: [String] = []

    func registrar(_ datos: DatosDeRegistro) async throws -> ResultadoDeRegistro {
        candado.withLock { registrados.append(datos) }
        if let errorAlRegistrar { throw errorAlRegistrar }
        return .enlaceEnviado(correo: datos.correo)
    }

    func reenviarVerificacion(correo: String) async throws {
        candado.withLock { reenvios.append(correo) }
        if let errorAlRegistrar { throw errorAlRegistrar }
    }

    func confirmarCorreo(enlace: String) async throws -> Sesion {
        candado.withLock { enlacesRecibidos.append(enlace) }
        if let errorAlConfirmar { throw errorAlConfirmar }
        return sesionAlConfirmar
    }
}

final class RepositorioDeConsentimientoFalso: RepositorioDeConsentimiento, @unchecked Sendable {
    private let candado = NSLock()
    var errorAlAceptar: ErrorDeConsentimiento?
    var errorAlConsultar: ErrorDeConsentimiento?
    var errorAlRevocar: ErrorDeConsentimiento?
    /// H-6 · Se ejecuta durante la consulta, antes de responder (p. ej., llega el enlace del correo a media consulta).
    var alConsultar: (@Sendable () -> Void)?
    /// Versiones del aviso que el "servidor" tiene aceptadas (estado vigente).
    private(set) var aceptadas: Set<String>
    private(set) var llamadasAAceptar: [(version: String, finalidades: Set<FinalidadSecundaria>)] = []
    private(set) var versionesConsultadas: [String] = []
    private(set) var revocaciones: [String] = []
    private let bitacora: Bitacora?

    init(aceptadas: Set<String> = [], bitacora: Bitacora? = nil) {
        self.aceptadas = aceptadas
        self.bitacora = bitacora
    }

    func revocarAviso(version: String) async throws {
        bitacora?.anotar("revocarAviso")
        candado.withLock { revocaciones.append(version) }
        if let errorAlRevocar { throw errorAlRevocar }
        _ = candado.withLock { aceptadas.remove(version) }
    }

    func aceptarAviso(version: String, finalidades: Set<FinalidadSecundaria>) async throws {
        candado.withLock { llamadasAAceptar.append((version, finalidades)) }
        if let errorAlAceptar { throw errorAlAceptar }
        _ = candado.withLock { aceptadas.insert(version) }
    }

    func avisoAceptado(version: String) async throws -> Bool {
        bitacora?.anotar("avisoAceptado")
        candado.withLock { versionesConsultadas.append(version) }
        alConsultar?()
        if let errorAlConsultar { throw errorAlConsultar }
        return candado.withLock { aceptadas.contains(version) }
    }
}

// C-03 · Fakes del perfil. El repositorio simula el servidor: un solo perfil por cuenta, la RPC es idempotente
// (`creado = false` si ya existía) y no deja borrar la foto que usa el perfil (`avatars_baja`).

final class RepositorioDePerfilFalso: RepositorioDePerfil, @unchecked Sendable {
    private let candado = NSLock()
    let bitacora: Bitacora
    let usuarioId: String
    /// El perfil guardado en el "servidor".
    var guardado: Perfil?
    /// Fotos que existen en el bucket.
    private(set) var fotos: Set<String> = []
    var errorAlConsultar: ErrorDePerfil?
    var errorAlSubir: ErrorDePerfil?
    var errorAlCrear: ErrorDePerfil?
    /// Respuesta perdida: el servidor guarda, pero la llamada lanza este error.
    var errorTrasGuardar: ErrorDePerfil?
    var errorAlBorrar: ErrorDePerfil?
    /// Otro dispositivo crea este perfil justo antes de que llegue la RPC (carrera, CP-174b).
    var otroDispositivoGanaConPerfil: Perfil?
    private var contador = 0
    private(set) var datosRecibidos: [DatosDePerfilNormalizados] = []
    private(set) var rutasRecibidas: [String?] = []
    private(set) var fotosSubidas: [FotoProcesada] = []
    private(set) var borradas: [String] = []

    init(bitacora: Bitacora = Bitacora(), usuarioId: String = "u-1", guardado: Perfil? = nil) {
        self.bitacora = bitacora
        self.usuarioId = usuarioId
        self.guardado = guardado
        if let ruta = guardado?.rutaDeFoto { fotos.insert(ruta) }
    }

    func perfilPropio() async throws -> Perfil? {
        bitacora.anotar("perfilPropio")
        if let errorAlConsultar { throw errorAlConsultar }
        return candado.withLock { guardado }
    }

    func subirFoto(_ foto: FotoProcesada) async throws -> String {
        bitacora.anotar("subirFoto")
        if let errorAlSubir { throw errorAlSubir }
        return candado.withLock {
            contador += 1
            let ruta = "\(usuarioId)/foto-\(contador).jpg"
            fotos.insert(ruta)
            fotosSubidas.append(foto)
            return ruta
        }
    }

    func crearPerfil(_ datos: DatosDePerfilNormalizados, rutaDeFoto: String?) async throws -> PerfilGuardado {
        bitacora.anotar("crearPerfil")
        candado.withLock {
            datosRecibidos.append(datos)
            rutasRecibidas.append(rutaDeFoto)
            if let otro = otroDispositivoGanaConPerfil, guardado == nil {
                guardado = otro
                if let ruta = otro.rutaDeFoto { fotos.insert(ruta) }
            }
        }
        if let errorAlCrear { throw errorAlCrear }
        let resultado: PerfilGuardado = candado.withLock {
            if let existente = guardado { return PerfilGuardado(perfil: existente, creado: false) }
            let nuevo = Perfil(usuarioId: usuarioId, nombre: datos.nombre, apellidos: datos.apellidos,
                               tipos: datos.tipos, rutaDeFoto: rutaDeFoto, fechaDeNacimiento: datos.fechaDeNacimiento)
            guardado = nuevo
            return PerfilGuardado(perfil: nuevo, creado: true)
        }
        if let errorTrasGuardar { throw errorTrasGuardar }
        return resultado
    }

    func borrarFoto(ruta: String) async throws {
        bitacora.anotar("borrarFoto(\(ruta))")
        candado.withLock { borradas.append(ruta) }
        if let errorAlBorrar { throw errorAlBorrar }
        // `avatars_baja`: la foto del perfil no se borra (0 filas, sin error).
        candado.withLock { if ruta != guardado?.rutaDeFoto { fotos.remove(ruta) } }
    }

    // C-05 · `registrar_fecha_de_nacimiento`: una sola vez; la misma fecha otra vez no cambia nada (CP-222d).
    var errorAlRegistrarFecha: ErrorDePerfil?
    /// Respuesta perdida: el servidor guarda la fecha, pero la llamada lanza este error.
    var errorTrasRegistrarFecha: ErrorDePerfil?
    private(set) var fechasRecibidas: [FechaCivil] = []

    func registrarFechaDeNacimiento(_ fecha: FechaCivil) async throws {
        bitacora.anotar("registrarFecha(\(fecha))")
        if let errorAlRegistrarFecha { throw errorAlRegistrarFecha }
        let error: ErrorDePerfil? = candado.withLock {
            fechasRecibidas.append(fecha)
            guard let actual = guardado else { return .desconocido }
            if let ya = actual.fechaDeNacimiento { return ya == fecha ? nil : .fechaYaRegistrada }
            guardado = Perfil(usuarioId: actual.usuarioId, nombre: actual.nombre, apellidos: actual.apellidos,
                              tipos: actual.tipos, rutaDeFoto: actual.rutaDeFoto, fechaDeNacimiento: fecha)
            return nil
        }
        if let error { throw error }
        if let errorTrasRegistrarFecha { throw errorTrasRegistrarFecha }
    }
}

/// Procesador falso: no toca bytes reales, solo deja ver que la foto pasó por él.
struct ProcesadorDeFotoFalso: ProcesadorDeFoto {
    let bitacora: Bitacora
    var error: ErrorDePerfil?

    init(bitacora: Bitacora = Bitacora(), error: ErrorDePerfil? = nil) {
        self.bitacora = bitacora
        self.error = error
    }

    func procesar(_ foto: FotoOriginal) throws -> FotoProcesada {
        bitacora.anotar("procesar")
        if let error { throw error }
        return FotoProcesada(bytesJpeg: [0xFF, 0xD8, 0xFF] + [UInt8(truncatingIfNeeded: foto.bytes.count)])
    }
}

final class MarcaDePerfilFalsa: MarcaDePerfilConfirmado, @unchecked Sendable {
    private let candado = NSLock()
    private let bitacora: Bitacora?
    private var _usuarioId: String?
    var usuarioId: String? { candado.withLock { _usuarioId } }

    init(usuarioId: String? = nil, bitacora: Bitacora? = nil) {
        _usuarioId = usuarioId
        self.bitacora = bitacora
    }

    func guardar(usuarioId: String) async {
        bitacora?.anotar("guardarMarca")
        candado.withLock { _usuarioId = usuarioId }
    }

    func existe(usuarioId: String) async -> Bool {
        candado.withLock { _usuarioId == usuarioId }
    }

    func borrar() async {
        bitacora?.anotar("borrarMarca")
        candado.withLock { _usuarioId = nil }
    }
}

/// Bytes mínimos con la firma de cada formato (solo para Domain: no son imágenes completas).
enum BytesDePrueba {
    static let jpeg: [UInt8] = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]
    static let png: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00]
    static let heic: [UInt8] = [0x00, 0x00, 0x00, 0x18] + Array("ftypheic".utf8) + [0x00, 0x00]
    static let gif: [UInt8] = Array("GIF89a".utf8) + [0x01, 0x00]
    static let webp: [UInt8] = Array("RIFF".utf8) + [0x24, 0x00, 0x00, 0x00] + Array("WEBPVP8 ".utf8)

    /// Un JPEG de `tamano` bytes (firma JPEG y relleno).
    static func jpeg(tamano: Int) -> [UInt8] {
        jpeg + [UInt8](repeating: 0, count: tamano - jpeg.count)
    }
}
