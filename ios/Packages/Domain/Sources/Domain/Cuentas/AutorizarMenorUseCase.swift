// C-05 · El tutor acepta el aviso de privacidad vigente en nombre del menor (D-11; CP-227, CP-233d). Manda la versión
// vigente de Domain; el servidor la vuelve a exigir y sella tutor y fecha. `false` si ya estaba aceptado.
// Espejo en Android: domain/.../cuentas/AutorizarMenorUseCase.kt.

public struct AutorizarMenorUseCase: Sendable {
    private let repositorio: RepositorioDeTutela
    private let versionVigente: String

    public init(repositorio: RepositorioDeTutela, versionVigente: String = AvisoDePrivacidad.versionVigente) {
        self.repositorio = repositorio
        self.versionVigente = versionVigente
    }

    public func ejecutar(menorId: String) async throws -> Bool {
        try await repositorio.autorizar(menorId: menorId, versionDelAviso: versionVigente)
    }
}
