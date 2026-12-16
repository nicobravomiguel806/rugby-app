// C-05 · Errores de la tutela. `formatoInvalido` lo da Domain antes de la red; los demás los traduce Data desde la
// respuesta del servidor (ADR 0015). Espejo en Android: domain/.../cuentas/ErrorDeTutela.kt.

public enum ErrorDeTutela: Error, Equatable, Sendable {
    case formatoInvalido
    /// Inválido, vencido, ya usado, propio, o la pareja no es adulto + menor: siempre el mismo (respuesta neutra).
    case codigoInvalido
    /// 5 intentos fallidos en la última hora.
    case demasiadosIntentos
    /// Soy el tutor y no tengo el aviso de privacidad vigente.
    case tutorSinAviso
    /// El menor ya tiene 2 tutores (D-8).
    case limiteDeTutores
    case sinFechaDeNacimiento
    case noEresTutor
    /// D-6 · El menor cambió su foto después de que el tutor la vio: no se aprobó nada (H-1).
    case fotoCambio
    case menorDe13
    case sinConexion
    case servidor
}
