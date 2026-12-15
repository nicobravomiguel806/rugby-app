// C-05 · Candado de D-1: un perfil sin fecha de nacimiento no entra a la app hasta capturarla (C-05 §3.8). Va después
// del candado de perfil de C-03. Con fecha guarda la marca de perfil confirmado; si la consulta falla (sin red o error
// del servidor), entra solo con la marca de ese usuario, que solo existe si el perfil ya tenía fecha (CP-222c).
// Espejo en Android: domain/.../cuentas/HayQuePedirLaFechaDeNacimientoUseCase.kt.

public enum EstadoDeLaFecha: Equatable, Sendable {
    case lista
    case hayQuePedirla
    case sinConexion
}

public struct HayQuePedirLaFechaDeNacimientoUseCase: Sendable {
    private let repositorio: RepositorioDePerfil
    private let marca: MarcaDePerfilConfirmado

    public init(repositorio: RepositorioDePerfil, marca: MarcaDePerfilConfirmado) {
        self.repositorio = repositorio
        self.marca = marca
    }

    public func ejecutar(usuarioId: String) async -> EstadoDeLaFecha {
        do {
            guard try await repositorio.perfilPropio()?.fechaDeNacimiento != nil else { return .hayQuePedirla }
            await marca.guardar(usuarioId: usuarioId)
            return .lista
        } catch {
            return await marca.existe(usuarioId: usuarioId) ? .lista : .sinConexion
        }
    }
}
