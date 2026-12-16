// C-05 · Mis vínculos de tutela, siempre del servidor (D-12: dos dispositivos ven lo mismo, sin caché local).
// Espejo en Android: domain/.../cuentas/ObtenerMisVinculosUseCase.kt.

public struct ObtenerMisVinculosUseCase: Sendable {
    private let repositorio: RepositorioDeTutela

    public init(repositorio: RepositorioDeTutela) {
        self.repositorio = repositorio
    }

    public func ejecutar() async throws -> [Vinculo] {
        try await repositorio.misVinculos()
    }
}
