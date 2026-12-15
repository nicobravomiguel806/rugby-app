// C-05 · D-6 / P-4: el tutor vigente aprueba la foto del menor; desde entonces también la ve el staff de su equipo
// (CP-232). Espejo en Android: domain/.../cuentas/AprobarFotoDelMenorUseCase.kt.

public struct AprobarFotoDelMenorUseCase: Sendable {
    private let repositorio: RepositorioDeTutela

    public init(repositorio: RepositorioDeTutela) {
        self.repositorio = repositorio
    }

    public func ejecutar(menorId: String) async throws {
        try await repositorio.aprobarFoto(menorId: menorId)
    }
}
