// C-05 · Pedir el código de vínculo al servidor (D-4, P-11): si ya hay uno vigente, el servidor devuelve ese. No se
// guarda en el dispositivo (C-05 §3.6). Espejo en Android: domain/.../cuentas/GenerarCodigoDeVinculoUseCase.kt.

public struct GenerarCodigoDeVinculoUseCase: Sendable {
    private let repositorio: RepositorioDeTutela

    public init(repositorio: RepositorioDeTutela) {
        self.repositorio = repositorio
    }

    public func ejecutar() async throws -> CodigoGenerado {
        try await repositorio.generarCodigo()
    }
}
