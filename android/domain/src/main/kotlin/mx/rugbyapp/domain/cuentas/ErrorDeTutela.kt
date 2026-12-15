package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Errores de la tutela. `FormatoInvalido` lo da Domain antes de la red; los demás los traduce Data desde la
 * respuesta del servidor (ADR 0015). Espejo en iOS: Domain/Cuentas/ErrorDeTutela.swift.
 */
sealed class ErrorDeTutela : Exception() {
    data object FormatoInvalido : ErrorDeTutela()
    /** Inválido, vencido, ya usado, propio, o la pareja no es adulto + menor: siempre el mismo (respuesta neutra). */
    data object CodigoInvalido : ErrorDeTutela()
    /** 5 intentos fallidos en la última hora. */
    data object DemasiadosIntentos : ErrorDeTutela()
    /** Soy el tutor y no tengo el aviso de privacidad vigente. */
    data object TutorSinAviso : ErrorDeTutela()
    /** El menor ya tiene 2 tutores (D-8). */
    data object LimiteDeTutores : ErrorDeTutela()
    data object SinFechaDeNacimiento : ErrorDeTutela()
    data object NoEresTutor : ErrorDeTutela()
    /** D-6 · El menor cambió su foto después de que el tutor la vio: no se aprobó nada (H-1). */
    data object FotoCambio : ErrorDeTutela()
    data object MenorDe13 : ErrorDeTutela()
    data object SinConexion : ErrorDeTutela()
    data object Servidor : ErrorDeTutela()
}
