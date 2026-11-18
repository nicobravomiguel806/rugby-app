import Observation
import Domain

/// C-03 · «Mi perfil» simplificado (P-6): foto, nombre y tipos. La foto se descarga con la sesión (CA-6).
/// Espejo en Android: presentation/.../cuentas/MiPerfilViewModel.kt.
@MainActor
@Observable
public final class MiPerfilViewModel {
    public let perfil: Perfil
    public private(set) var foto: [UInt8]?

    private let leerFoto: LeerFotoDePerfilUseCase

    public init(perfil: Perfil, leerFoto: LeerFotoDePerfilUseCase) {
        self.perfil = perfil
        self.leerFoto = leerFoto
    }

    public var nombreCompleto: String { "\(perfil.nombre) \(perfil.apellidos)" }
    /// En el orden fijo de los chips.
    public var tipos: [TipoDePerfil] { TipoDePerfil.ordenParaMostrar.filter(perfil.tipos.contains) }

    public func cargarFoto() async {
        guard foto == nil, let ruta = perfil.rutaDeFoto else { return }
        foto = await leerFoto.ejecutar(ruta: ruta)
    }
}
