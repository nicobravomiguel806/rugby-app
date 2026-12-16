import Observation
import Domain

/// C-05 · Estado de «Mis vínculos» (§3.8; CP-017, CP-229, CP-234d). Se consulta al servidor cada vez (D-12).
/// Espejo en Android: presentation/.../cuentas/MisVinculosViewModel.kt.
public enum EstadoDeMisVinculos: Equatable, Sendable {
    case cargando
    case listo([Vinculo])
    case error(ErrorDeTutela)
}

@MainActor
@Observable
public final class MisVinculosViewModel {
    public private(set) var estado: EstadoDeMisVinculos = .cargando
    /// `.sinTutor` muestra el aviso de que funciona como Fan (D-5).
    public private(set) var estadoDelMenor: EstadoDelMenor?
    public let esAdulto: Bool

    private let obtener: ObtenerMisVinculosUseCase
    private let obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase

    public init(obtener: ObtenerMisVinculosUseCase, obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase, esAdulto: Bool) {
        self.obtener = obtener
        self.obtenerEstadoDelMenor = obtenerEstadoDelMenor
        self.esAdulto = esAdulto
    }

    public var titulo: String { TextosDeTutela.vincular(esAdulto: esAdulto) }
    public var avisoDelMenor: String? { estadoDelMenor == .sinTutor ? TextosDeTutela.menorSinTutor : nil }

    public var vinculos: [Vinculo] {
        if case let .listo(vinculos) = estado { return vinculos }
        return []
    }

    public func descripcion(de vinculo: Vinculo) -> String { TextosDeTutela.descripcion(de: vinculo) }

    /// Del lado del tutor, un vínculo vigente abre el Perfil del menor (o la autorización si falta).
    public func sePuedeAbrir(_ vinculo: Vinculo) -> Bool { vinculo.rol == .soyTutor && vinculo.estado != .terminado }

    public func cargar() async {
        estado = .cargando
        do {
            estado = .listo(try await obtener.ejecutar())
        } catch {
            estado = .error(error as? ErrorDeTutela ?? .servidor)
        }
        estadoDelMenor = esAdulto ? .noAplica : try? await obtenerEstadoDelMenor.ejecutar()
    }
}
