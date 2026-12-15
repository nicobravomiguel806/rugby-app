// C-05 · Puerto del «hoy» civil de la Ciudad de México (P-6). Implementación: Data/Cuentas/RelojCivilDelSistema.
// Espejo en Android: domain/.../cuentas/RelojCivil.kt.

public protocol RelojCivil: Sendable {
    func hoyEnMexico() -> FechaCivil
}
