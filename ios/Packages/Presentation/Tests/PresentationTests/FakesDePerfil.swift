import Foundation
import Domain

// C-03 · Fakes de los puertos del perfil para los ViewModels. Espejo en Android: presentation/src/test/.../cuentas/FakesDePerfil.kt.

final class PerfilFalso: RepositorioDePerfil, LectorDeFotoDePerfil, @unchecked Sendable {
    var existente: Perfil?
    var error: ErrorDePerfil?
    private(set) var creados: [DatosDePerfilNormalizados] = []
    private(set) var rutas: [String?] = []
    private(set) var fechasRegistradas: [FechaCivil] = []

    func perfilPropio() async throws -> Perfil? {
        if let error { throw error }
        return existente
    }
    func subirFoto(_ foto: FotoProcesada) async throws -> String {
        if let error { throw error }
        return "u-1/foto.jpg"
    }
    func crearPerfil(_ datos: DatosDePerfilNormalizados, rutaDeFoto: String?) async throws -> PerfilGuardado {
        if let error { throw error }
        creados.append(datos)
        rutas.append(rutaDeFoto)
        let perfil = Perfil(usuarioId: "u-1", nombre: datos.nombre, apellidos: datos.apellidos, tipos: datos.tipos, rutaDeFoto: rutaDeFoto,
                            fechaDeNacimiento: datos.fechaDeNacimiento)
        existente = perfil
        return PerfilGuardado(perfil: perfil, creado: true)
    }
    func borrarFoto(ruta: String) async throws {}
    func registrarFechaDeNacimiento(_ fecha: FechaCivil) async throws {
        if let error { throw error }
        fechasRegistradas.append(fecha)
    }
    func leer(ruta: String) async throws -> [UInt8] {
        if let error { throw error }
        return [0xFF, 0xD8, 0xFF]
    }
}

struct ProcesadorFalso: ProcesadorDeFoto {
    func procesar(_ foto: FotoOriginal) throws -> FotoProcesada { FotoProcesada(bytesJpeg: [0xFF, 0xD8, 0xFF]) }
}

final class MarcaFalsa: MarcaDePerfilConfirmado, @unchecked Sendable {
    private(set) var usuarioId: String?
    func guardar(usuarioId: String) async { self.usuarioId = usuarioId }
    func existe(usuarioId: String) async -> Bool { self.usuarioId == usuarioId }
    func borrar() async { usuarioId = nil }
}

final class DescargadorFalso: DescargadorDeFotoDePrecarga, @unchecked Sendable {
    var foto: FotoOriginal?
    func descargar(url: String) async throws -> FotoOriginal {
        guard let foto else { throw ErrorDePerfil.sinConexion }
        return foto
    }
}

enum FotosDePrueba {
    static let jpeg: [UInt8] = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]
}

// C-05 · Fakes de la tutela. Espejo en Android: presentation/src/test/.../cuentas/FakesDePerfil.kt.

/// «Hoy» fijo de las pruebas: 2026-12-14 en la CDMX.
struct RelojFijo: RelojCivil {
    var hoy = FechaCivil(anio: 2026, mes: 12, dia: 14)
    func hoyEnMexico() -> FechaCivil { hoy }
}

/// Repositorio de tutela falso. `pausa` deja la llamada en vuelo para probar el doble toque (CP-234a).
final class TutelaFalsa: RepositorioDeTutela, @unchecked Sendable {
    var error: ErrorDeTutela?
    var vinculos: [Vinculo] = []
    var codigo = CodigoGenerado(codigo: try! CodigoDeVinculo.desde("K7M2QX"), vence: Date(timeIntervalSince1970: 1_797_445_800))
    var pausa: Duration = .zero
    private(set) var llamadas: [String] = []
    private(set) var codigosRecibidos: [String] = []

    private func registrar(_ llamada: String) async throws {
        llamadas.append(llamada)
        if pausa > .zero { try? await Task.sleep(for: pausa) }
        if let error { throw error }
    }

    func generarCodigo() async throws -> CodigoGenerado {
        try await registrar("generar")
        return codigo
    }
    func vincular(_ codigo: CodigoDeVinculo) async throws -> ResultadoDeVincular {
        codigosRecibidos.append(codigo.valor)
        try await registrar("vincular")
        return .vinculados(Self.menor)
    }
    func autorizar(menorId: String, versionDelAviso: String) async throws -> Bool {
        try await registrar("autorizar")
        return true
    }
    func misVinculos() async throws -> [Vinculo] {
        try await registrar("misVinculos")
        return vinculos
    }
    func corregirFecha(menorId: String, fecha: FechaCivil) async throws { try await registrar("corregir") }
    /// `profiles.photo_path` del menor en el "servidor" (H-1). Si el menor la cambia, aprobar otra da `fotoCambio`.
    var rutaDeFoto: String? = "m-1/a.jpg"
    private(set) var rutasAprobadas: [String] = []
    func rutaDeFotoDelMenor(menorId: String) async throws -> String? { rutaDeFoto }
    func aprobarFoto(menorId: String, ruta: String) async throws {
        try await registrar("aprobarFoto")
        if ruta != rutaDeFoto { throw ErrorDeTutela.fotoCambio }
        rutasAprobadas.append(ruta)
    }

    static let menor = Vinculo(otraPersonaId: "m-1", nombre: "Mateo", apellidos: "Ruiz", rol: .soyTutor, estado: .faltaAutorizacion,
                               fechaDeNacimiento: FechaCivil(anio: 2011, mes: 6, dia: 1))
}
