// C-03 · P-2: marca local «este usuario ya tiene perfil», para entrar sin red. Solo guarda el id del usuario, ningún
// dato personal, y se borra al cerrar sesión (domain-model.md §1, «Perfil sin conexión»). Guardarla o borrarla nunca
// falla hacia afuera. Implementación (Fase 2): Data/Cuentas/AlmacenDeMarcaDePerfil.
// Espejo en Android: domain/.../cuentas/MarcaDePerfilConfirmado.kt.

public protocol MarcaDePerfilConfirmado: Sendable {
    func guardar(usuarioId: String) async
    func existe(usuarioId: String) async -> Bool
    func borrar() async
}

/// No guarda nada. Es el valor por defecto de `CerrarSesionUseCase` para no romper a los llamadores de C-02.
public struct MarcaDePerfilNula: MarcaDePerfilConfirmado {
    public init() {}
    public func guardar(usuarioId: String) async {}
    public func existe(usuarioId: String) async -> Bool { false }
    public func borrar() async {}
}
