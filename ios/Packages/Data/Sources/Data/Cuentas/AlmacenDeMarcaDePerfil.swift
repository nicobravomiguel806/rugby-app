// C-03 · P-2: la marca «este usuario ya tiene perfil» para entrar sin red. Solo guarda el `usuarioId` (ningún dato
// personal) en `UserDefaults`, sin cifrar, como aprobó el PO. Se borra al cerrar sesión (CP-177e).
// Espejo en Android: data/.../cuentas/AlmacenDeMarcaDePerfil.kt.
import Foundation
import Domain

public final class AlmacenDeMarcaDePerfil: MarcaDePerfilConfirmado, @unchecked Sendable {
    static let clave = "mx.rugbyapp.perfil.confirmado"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func guardar(usuarioId: String) async {
        defaults.set(usuarioId, forKey: Self.clave)
    }

    public func existe(usuarioId: String) async -> Bool {
        defaults.string(forKey: Self.clave) == usuarioId
    }

    public func borrar() async {
        defaults.removeObject(forKey: Self.clave)
    }
}
