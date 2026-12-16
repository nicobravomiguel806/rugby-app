import Observation
import Domain

/// C-05 · Estado de «Vincular» (§3.8; CP-225, CP-233, CP-234a, CP-234c).
/// Espejo en Android: presentation/.../cuentas/VincularViewModel.kt.
public enum EstadoDeVincular: Equatable, Sendable {
    case editando
    case vinculando
    case vinculado(ResultadoDeVincular)
    /// «Reintentar» manda el mismo código, que se conserva en memoria (CP-234c).
    case error(ErrorDeTutela)
}

/// C-05 · Sin lógica de negocio: normaliza y canjea con `VincularTutorUseCase`. Un doble toque manda una sola llamada.
@MainActor
@Observable
public final class VincularViewModel {
    public var codigo = ""
    public private(set) var estado: EstadoDeVincular = .editando

    private let vincular: VincularTutorUseCase

    public init(vincular: VincularTutorUseCase) {
        self.vincular = vincular
    }

    public func enviar() async {
        guard estado != .vinculando else { return }
        if case .vinculado = estado { return }
        estado = .vinculando
        do {
            estado = .vinculado(try await vincular.ejecutar(codigoEscrito: codigo))
        } catch {
            estado = .error(error as? ErrorDeTutela ?? .servidor)
        }
    }

    public func reintentar() async {
        await enviar()
    }
}
