import Foundation
import Domain

// C-03 · Fakes de los puertos del perfil para los ViewModels. Espejo en Android: presentation/src/test/.../cuentas/FakesDePerfil.kt.

final class PerfilFalso: RepositorioDePerfil, LectorDeFotoDePerfil, @unchecked Sendable {
    var existente: Perfil?
    var error: ErrorDePerfil?
    private(set) var creados: [DatosDePerfilNormalizados] = []
    private(set) var rutas: [String?] = []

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
        let perfil = Perfil(usuarioId: "u-1", nombre: datos.nombre, apellidos: datos.apellidos, tipos: datos.tipos, rutaDeFoto: rutaDeFoto)
        existente = perfil
        return PerfilGuardado(perfil: perfil, creado: true)
    }
    func borrarFoto(ruta: String) async throws {}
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
