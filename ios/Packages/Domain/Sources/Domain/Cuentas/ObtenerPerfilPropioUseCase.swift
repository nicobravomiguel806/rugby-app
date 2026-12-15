// C-03 · El perfil del usuario de la sesión, o `nil`. Espejo en Android: domain/.../cuentas/ObtenerPerfilPropioUseCase.kt.

public struct ObtenerPerfilPropioUseCase: Sendable {
    private let repositorio: RepositorioDePerfil

    public init(repositorio: RepositorioDePerfil) {
        self.repositorio = repositorio
    }

    public func ejecutar() async throws -> Perfil? {
        try await repositorio.perfilPropio()
    }
}
