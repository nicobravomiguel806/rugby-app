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
/// C-05 · `conPerfil` ya tiene fecha de nacimiento (adulto). `conPerfilSinFecha`: perfil de antes de C-05 (pide la
/// fecha, D-1). `menorSinFecha`: igual, pero el servidor del escenario guarda la fecha de un menor de 15 sin importar la
/// elegida (las pruebas de UI no manejan el selector de fecha). La tutela del escenario responde sin red real.
struct EscenarioDePruebaDePerfil {
    static let variable = "RUGBYAPP_ESCENARIO_PERFIL"

    let sesion: RepositorioDeSesion
    let registro: RepositorioDeRegistro
    let consentimiento: RepositorioDeConsentimiento
    let perfil: PerfilDeEscenario
    let marca: MarcaDePerfilConfirmado
    let descargador: DescargadorDeFotoDePrecarga
    let tutela: RepositorioDeTutela
    let reloj: RelojCivil

    init?(entorno: [String: String]) {
        guard let nombre = entorno[Self.variable] else { return nil }
        let usuario = Sesion(usuarioId: "u-escenario", correo: "daniela@ejemplo.mx", nombre: "Daniela Pérez",
                             nombreDePila: "Daniela", apellidos: "Pérez López")
        let sesionDeEscenario = SesionDeEscenario(sesion: nombre == "registroConCorreo" ? nil : usuario)
        sesion = sesionDeEscenario
        registro = RegistroDeEscenario(sesion: sesionDeEscenario, usuario: usuario)
        consentimiento = ConsentimientoDeEscenario(aceptado: nombre != "avisoPendiente")
        let reloj = RelojDeEscenario()
        let existente = Perfil(usuarioId: usuario.usuarioId, nombre: "Daniela", apellidos: "Pérez López", tipos: [.fan], rutaDeFoto: nil,
                               fechaDeNacimiento: nombre == "conPerfil" ? FechaCivil(anio: 1990, mes: 5, dia: 10) : nil)
        let hoy = reloj.hoyEnMexico()
        perfil = PerfilDeEscenario(
            existente: ["conPerfil", "conPerfilSinFecha", "menorSinFecha"].contains(nombre) ? existente : nil,
            sinRed: nombre.hasPrefix("sinRed"),
            fechaQueGuardaElServidor: nombre == "menorSinFecha" ? FechaCivil(anio: hoy.anio - 15, mes: hoy.mes, dia: min(hoy.dia, 28)) : nil
        )
        marca = MarcaDeEscenario(usuarioId: nombre == "sinRedConMarca" ? usuario.usuarioId : nil)
        descargador = DescargadorDeEscenario()
        tutela = TutelaDeEscenario()
        self.reloj = reloj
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
    private let fechaQueGuardaElServidor: FechaCivil?

    init(existente: Perfil?, sinRed: Bool, fechaQueGuardaElServidor: FechaCivil? = nil) {
        self.existente = existente
        self.sinRed = sinRed
        self.fechaQueGuardaElServidor = fechaQueGuardaElServidor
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
                               rutaDeFoto: rutaDeFoto, fechaDeNacimiento: datos.fechaDeNacimiento)
            existente = nuevo
            return PerfilGuardado(perfil: nuevo, creado: true)
        }
    }
    func borrarFoto(ruta: String) async throws {}
    func leer(ruta: String) async throws -> [UInt8] { throw ErrorDePerfil.sinConexion }
    func registrarFechaDeNacimiento(_ fecha: FechaCivil) async throws {
        if sinRed { throw ErrorDePerfil.sinConexion }
        candado.withLock {
            guard let actual = existente else { return }
            existente = Perfil(usuarioId: actual.usuarioId, nombre: actual.nombre, apellidos: actual.apellidos, tipos: actual.tipos,
                               rutaDeFoto: actual.rutaDeFoto, fechaDeNacimiento: fechaQueGuardaElServidor ?? fecha)
        }
    }
}

/// C-05 · El «hoy» real de la CDMX: las fechas del escenario son relativas a él.
private struct RelojDeEscenario: RelojCivil {
    func hoyEnMexico() -> FechaCivil {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "America/Mexico_City")!
        let partes = calendario.dateComponents([.year, .month, .day], from: Date())
        return FechaCivil(anio: partes.year!, mes: partes.month!, dia: partes.day!)
    }
}

/// C-05 · Tutela sin red real: sin vínculos, un código fijo que vence en 48 h y cualquier código válido vincula a un menor.
private final class TutelaDeEscenario: RepositorioDeTutela, @unchecked Sendable {
    func generarCodigo() async throws -> CodigoGenerado {
        CodigoGenerado(codigo: try CodigoDeVinculo.desde("K7M2QX"), vence: Date().addingTimeInterval(48 * 3600))
    }
    func vincular(_ codigo: CodigoDeVinculo) async throws -> ResultadoDeVincular {
        .vinculados(Vinculo(otraPersonaId: "m-escenario", nombre: "Mateo", apellidos: "Ruiz", rol: .soyTutor, estado: .faltaAutorizacion,
                            fechaDeNacimiento: FechaCivil(anio: 2011, mes: 6, dia: 1)))
    }
    func autorizar(menorId: String, versionDelAviso: String) async throws -> Bool { true }
    func misVinculos() async throws -> [Vinculo] { [] }
    func corregirFecha(menorId: String, fecha: FechaCivil) async throws {}
    func rutaDeFotoDelMenor(menorId: String) async throws -> String? { nil }
    func aprobarFoto(menorId: String, ruta: String) async throws {}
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
