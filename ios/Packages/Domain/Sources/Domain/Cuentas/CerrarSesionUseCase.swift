// SP-04 · Regla de domain-model.md §1 (P-8): cerrar sesión cierra solo este dispositivo. Primero borra siempre
// la sesión local, aunque no haya red, y después intenta revocarla; si la revocación falla, el cierre local se
// mantiene (CP-155). C-02 · ADR 0011: sin red el cierre es solo local, no se guarda nada y el aviso no cambia (CP-167a).
// C-03 · P-2: justo después de borrar la sesión local borra la marca de perfil confirmado, aunque no haya red (CP-177e).
// Espejo en Android: domain/.../cuentas/CerrarSesionUseCase.kt.

public struct CerrarSesionUseCase: Sendable {
    private let repositorio: RepositorioDeSesion
    private let marca: MarcaDePerfilConfirmado

    public init(repositorio: RepositorioDeSesion, marca: MarcaDePerfilConfirmado = MarcaDePerfilNula()) {
        self.repositorio = repositorio
        self.marca = marca
    }

    public func ejecutar() async throws {
        try await repositorio.borrarSesionLocal()
        await marca.borrar()
        try? await repositorio.revocarSesionEnServidor()
    }
}
