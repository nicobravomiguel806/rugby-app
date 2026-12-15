import Observation
import Domain

/// C-03 · «¿Cómo participas?» (CA-1, CA-2, CA-3; §3.8). Fan viene marcado y se puede desmarcar si se elige otro tipo.
/// Sin lógica de negocio: la regla «al menos un tipo» la da `ValidadorDePerfil`. Espejo en Android:
/// presentation/.../cuentas/TiposDePerfilViewModel.kt.
@MainActor
@Observable
public final class TiposDePerfilViewModel {
    public private(set) var tipos: Set<TipoDePerfil>
    public private(set) var error: ErrorDePerfil?
    /// Todos los tipos, también Médico y Árbitro: son declarativos (CA-3).
    public let opciones = TipoDePerfil.ordenParaMostrar

    private let validador = ValidadorDePerfil()

    public init(tipos: Set<TipoDePerfil>) {
        self.tipos = tipos
    }

    public func alternar(_ tipo: TipoDePerfil) {
        if tipos.contains(tipo) { tipos.remove(tipo) } else { tipos.insert(tipo) }
        if !tipos.isEmpty { error = nil }
    }

    /// `true` si se puede pasar a los datos; si no, publica `sinTipos` (CA-2).
    public func continuar() -> Bool {
        let sinTipos = validador.validar(DatosDePerfil(nombre: "", apellidos: "", tipos: tipos)).contains(.sinTipos)
        error = sinTipos ? .sinTipos : nil
        return !sinTipos
    }
}
