// C-03 · Candado de CA-7 (P-2): sin perfil no se entra a la app. Pregunta al servidor: con perfil guarda la marca y da
// `.listo`; sin perfil, `.hayQueCrearlo`. Si la consulta falla (sin red o error del servidor), entra solo si este
// dispositivo ya confirmó el perfil de ese usuario; si no, `.sinConexion` (domain-model.md §1, «Perfil sin conexión»).
// Espejo en Android: domain/.../cuentas/HayQueCrearElPerfilUseCase.kt.

public struct HayQueCrearElPerfilUseCase: Sendable {
    private let repositorio: RepositorioDePerfil
    private let marca: MarcaDePerfilConfirmado

    public init(repositorio: RepositorioDePerfil, marca: MarcaDePerfilConfirmado) {
        self.repositorio = repositorio
        self.marca = marca
    }

    public func ejecutar(usuarioId: String) async -> EstadoDelPerfil {
        do {
            guard try await repositorio.perfilPropio() != nil else { return .hayQueCrearlo }
            await marca.guardar(usuarioId: usuarioId)
            return .listo
        } catch {
            return await marca.existe(usuarioId: usuarioId) ? .listo : .sinConexion
        }
    }
}
