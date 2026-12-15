import Foundation

// C-05 · Respuestas del servidor al generar y al canjear un código (D-4, P-11). `vence` es la hora del servidor.
// Espejo en Android: domain/.../cuentas/ResultadoDeVincular.kt.

public struct CodigoGenerado: Equatable, Sendable {
    public let codigo: CodigoDeVinculo
    public let vence: Date

    public init(codigo: CodigoDeVinculo, vence: Date) {
        self.codigo = codigo
        self.vence = vence
    }
}

public enum ResultadoDeVincular: Equatable, Sendable {
    case vinculados(Vinculo)
    /// Ya estaban vinculados (reintento tras perder la respuesta, CP-225g / CP-233c). También es un éxito.
    case yaVinculados(Vinculo)

    public var vinculo: Vinculo {
        switch self {
        case .vinculados(let vinculo), .yaVinculados(let vinculo): return vinculo
        }
    }
}
