#if DEBUG
import Foundation
import Domain

/// C-03 · CP-177 (UI): escenario de fakes para las pruebas de UI del candado de CA-7, sin red real. Solo existe en Debug y
/// solo se activa si el proceso arranca con `RUGBYAPP_ESCENARIO_PERFIL` (lo pone `CrearPerfilUITests`). Espejo en
/// Android: app/src/main/kotlin/mx/rugbyapp/app/cuentas/EscenarioDePruebaDePerfil.kt.
///
/// Escenarios: `sinPerfil` (sesión, aviso aceptado, sin perfil), `conPerfil`, `sinRed` (sesión y aviso, el servidor no
/// responde y no hay marca), `sinRedConMarca`, `avisoPendiente` (sesión sin aviso aceptado y sin perfil) y
/// `registroConCorreo` (R-31: sin sesión al arrancar, aviso aceptado en el formulario y sin perfil; el enlace del correo
/// `rugbyapp://auth-callback?code=…` abre la sesión). En todos, un enlace con error es Enlace inválido.
struct EscenarioDePruebaDePerfil {
    static let variable = "RUGBYAPP_ESCENARIO_PERFIL"

    let sesion: RepositorioDeSesion
    let registro: RepositorioDeRegistro
    let consentimiento: RepositorioDeConsentimiento
    let perfil: PerfilDeEscenario
    let marca: MarcaDePerfilConfirmado
    let descargador: DescargadorDeFotoDePrecarga

    init?(entorno: [String: String]) {
        guard let nombre = entorno[Self.variable] else { return nil }
        let usuario = Sesion(usuarioId: "u-escenario", correo: "daniela@ejemplo.mx", nombre: "Daniela Pérez",
                             nombreDePila: "Daniela", apellidos: "Pérez López")
        let sesionDeEscenario = SesionDeEscenario(sesion: nombre == "registroConCorreo" ? nil : usuario)
        sesion = sesionDeEscenario
        registro = RegistroDeEscenario(sesion: sesionDeEscenario, usuario: usuario)
        consentimiento = ConsentimientoDeEscenario(aceptado: nombre != "avisoPendiente")
        let existente = Perfil(usuarioId: usuario.usuarioId, nombre: "Daniela", apellidos: "Pérez López", tipos: [.fan], rutaDeFoto: nil)
        perfil = PerfilDeEscenario(existente: nombre == "conPerfil" ? existente : nil, sinRed: nombre.hasPrefix("sinRed"))
        marca = MarcaDeEscenario(usuarioId: nombre == "sinRedConMarca" ? usuario.usuarioId : nil)
        descargador = DescargadorDeEscenario()
    }
}

private final class SesionDeEscenario: RepositorioDeSesion, @unchecked Sendable {
    private let candado = NSLock()
    private var guardada: Sesion?
    init(sesion: Sesion?) { guardada = sesion }
    func abrir(_ sesion: Sesion) { candado.withLock { guardada = sesion } }
    func iniciarSesion(con credencial: CredencialNativa, nonce: String) async throws -> Sesion { throw ErrorDeAutenticacion.sinConexion }
    func iniciarSesion(correo: String, contrasena: String) async throws -> Sesion { throw ErrorDeAutenticacion.sinConexion }
    func sesionActual() async -> Sesion? { candado.withLock { guardada } }
    func borrarSesionLocal() async throws { candado.withLock { guardada = nil } }
    func revocarSesionEnServidor() async throws {}
}

/// R-31 · El canje del enlace del correo: con `code` abre la sesión del escenario; con error (o sin `code`), Enlace inválido.
private struct RegistroDeEscenario: RepositorioDeRegistro {
    let sesion: SesionDeEscenario
    let usuario: Sesion
    func registrar(_ datos: DatosDeRegistro) async throws -> ResultadoDeRegistro { .enlaceEnviado(correo: datos.correo) }
    func reenviarVerificacion(correo: String) async throws {}
    func confirmarCorreo(enlace: String) async throws -> Sesion {
        try? await Task.sleep(for: .seconds(1)) // como el canje real: termina con la hoja ya en pantalla
        guard enlace.contains("code="), !enlace.contains("error") else { throw ErrorDeRegistro.enlaceInvalido }
        sesion.abrir(usuario)
        return usuario
    }
}

private final class ConsentimientoDeEscenario: RepositorioDeConsentimiento, @unchecked Sendable {
    private let candado = NSLock()
    private var aceptado: Bool
    init(aceptado: Bool) { self.aceptado = aceptado }
    func aceptarAviso(version: String, finalidades: Set<FinalidadSecundaria>) async throws { candado.withLock { aceptado = true } }
    func avisoAceptado(version: String) async throws -> Bool { candado.withLock { aceptado } }
    func revocarAviso(version: String) async throws { candado.withLock { aceptado = false } }
}

final class PerfilDeEscenario: RepositorioDePerfil, LectorDeFotoDePerfil, @unchecked Sendable {
    private let candado = NSLock()
    private var existente: Perfil?
    private let sinRed: Bool

    init(existente: Perfil?, sinRed: Bool) {
        self.existente = existente
        self.sinRed = sinRed
    }

    func perfilPropio() async throws -> Perfil? {
        if sinRed { throw ErrorDePerfil.sinConexion }
        return candado.withLock { existente }
    }
    func subirFoto(_ foto: FotoProcesada) async throws -> String { "u-escenario/foto.jpg" }
    func crearPerfil(_ datos: DatosDePerfilNormalizados, rutaDeFoto: String?) async throws -> PerfilGuardado {
        candado.withLock {
            if let existente { return PerfilGuardado(perfil: existente, creado: false) }
            let nuevo = Perfil(usuarioId: "u-escenario", nombre: datos.nombre, apellidos: datos.apellidos, tipos: datos.tipos,
                               rutaDeFoto: rutaDeFoto)
            existente = nuevo
            return PerfilGuardado(perfil: nuevo, creado: true)
        }
    }
    func borrarFoto(ruta: String) async throws {}
    func leer(ruta: String) async throws -> [UInt8] { throw ErrorDePerfil.sinConexion }
}

private final class MarcaDeEscenario: MarcaDePerfilConfirmado, @unchecked Sendable {
    private let candado = NSLock()
    private var usuarioId: String?
    init(usuarioId: String?) { self.usuarioId = usuarioId }
    func guardar(usuarioId: String) async { candado.withLock { self.usuarioId = usuarioId } }
    func existe(usuarioId: String) async -> Bool { candado.withLock { self.usuarioId == usuarioId } }
    func borrar() async { candado.withLock { usuarioId = nil } }
}

private struct DescargadorDeEscenario: DescargadorDeFotoDePrecarga {
    func descargar(url: String) async throws -> FotoOriginal { throw ErrorDePerfil.sinConexion }
}
#endif
