import Foundation
import Observation
import Domain

/// C-05 · Estado de «Código de vínculo» (§3.8; CP-224, CP-234b). El código no se guarda en el dispositivo: al volver se
/// pide otra vez al servidor, que devuelve el mismo si sigue vigente (P-11).
/// Espejo en Android: presentation/.../cuentas/CodigoDeVinculoViewModel.kt.
public enum EstadoDeCodigoDeVinculo: Equatable, Sendable {
    case cargando
    case listo(CodigoGenerado)
    case error(ErrorDeTutela)
}

@MainActor
@Observable
public final class CodigoDeVinculoViewModel {
    public private(set) var estado: EstadoDeCodigoDeVinculo = .cargando
    /// El texto cambia si lo comparte el adulto o el menor.
    public let esAdulto: Bool

    private let generar: GenerarCodigoDeVinculoUseCase
    private let zona: TimeZone
    private var pidiendo = false

    public init(generar: GenerarCodigoDeVinculoUseCase, esAdulto: Bool, zona: TimeZone = .current) {
        self.generar = generar
        self.esAdulto = esAdulto
        self.zona = zona
    }

    public var codigo: String? {
        if case let .listo(generado) = estado { return generado.codigo.valor }
        return nil
    }

    /// «Vence el <fecha y hora>» (CP-234b).
    public var vence: String? {
        if case let .listo(generado) = estado { return TextosDeTutela.vence(generado.vence, zona: zona) }
        return nil
    }

    public var aviso: String { esAdulto ? TextosDeTutela.compartelo : TextosDeTutela.comparteloElMenor }

    public func cargar() async {
        guard !pidiendo else { return }
        pidiendo = true
        defer { pidiendo = false }
        estado = .cargando
        do {
            estado = .listo(try await generar.ejecutar())
        } catch {
            estado = .error(error as? ErrorDeTutela ?? .servidor)
        }
    }
}
