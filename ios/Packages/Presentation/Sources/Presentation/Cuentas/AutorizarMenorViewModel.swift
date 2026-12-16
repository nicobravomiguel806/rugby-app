import Observation
import Domain

/// C-05 · Estado de «Autoriza a <nombre>» (D-11, §3.8; CP-227, CP-233d, CP-234a).
/// Espejo en Android: presentation/.../cuentas/AutorizarMenorViewModel.kt.
public enum EstadoDeAutorizarMenor: Equatable, Sendable {
    case pendiente
    case autorizando
    /// Autorizado ahora o ya lo estaba (otro dispositivo): los dos llevan al Perfil del menor.
    case autorizado
    case error(ErrorDeTutela)
}

/// C-05 · Sin lógica de negocio: acepta el aviso vigente en nombre del menor con `AutorizarMenorUseCase`.
@MainActor
@Observable
public final class AutorizarMenorViewModel {
    public let menor: Vinculo
    public private(set) var estado: EstadoDeAutorizarMenor = .pendiente

    private let autorizar: AutorizarMenorUseCase

    public init(menor: Vinculo, autorizar: AutorizarMenorUseCase) {
        self.menor = menor
        self.autorizar = autorizar
    }

    public var titulo: String { "Autoriza a \(menor.nombre)" }
    public var boton: String { "Acepto en nombre de \(menor.nombre)" }

    public func aceptar() async {
        guard estado != .autorizando, estado != .autorizado else { return }
        estado = .autorizando
        do {
            _ = try await autorizar.ejecutar(menorId: menor.otraPersonaId)
            estado = .autorizado
        } catch {
            estado = .error(error as? ErrorDeTutela ?? .servidor)
        }
    }
}
