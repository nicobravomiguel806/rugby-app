// C-03 · Tipos de perfil (domain-model.md §1). Son declarativos y no dan permisos (D-1, CA-3).
// Los valores crudos son los de `public.tipo_perfil` en el servidor. Espejo en Android: domain/.../cuentas/TipoDePerfil.kt.

public enum TipoDePerfil: String, CaseIterable, Equatable, Hashable, Sendable {
    case fan
    case jugador
    case entrenador
    case manager
    case medico
    case arbitro
    case padre

    /// Fan es el tipo por defecto y el único con el que la foto es opcional (CA-2, CA-5).
    public var esFan: Bool { self == .fan }

    /// Orden fijo para mostrar los chips: el de `public.tipo_perfil`.
    public static let ordenParaMostrar: [TipoDePerfil] = allCases
}
