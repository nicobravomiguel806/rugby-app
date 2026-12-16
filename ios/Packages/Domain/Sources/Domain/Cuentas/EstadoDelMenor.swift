// C-05 · Cómo funciona la cuenta de la sesión según su edad y su tutela (D-5, D-9, D-11; CP-017, CP-229).
// Espejo en Android: domain/.../cuentas/EstadoDelMenor.kt.

public enum EstadoDelMenor: Equatable, Sendable {
    /// Adulto: no aplica.
    case noAplica
    /// Menor (o edad desconocida, P-6) sin tutor vigente: funciona como Fan.
    case sinTutor
    /// Con tutor vigente que no ha aceptado el aviso en su nombre: sigue funcionando como Fan.
    case faltaAutorizacion
    case autorizado
}
