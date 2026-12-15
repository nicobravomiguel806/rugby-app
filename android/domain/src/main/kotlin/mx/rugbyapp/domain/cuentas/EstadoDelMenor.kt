package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Cómo funciona la cuenta de la sesión según su edad y su tutela (D-5, D-9, D-11; CP-017, CP-229).
 * `NO_APLICA`: adulto. `SIN_TUTOR`: menor (o edad desconocida, P-6) sin tutor vigente, funciona como Fan.
 * `FALTA_AUTORIZACION`: con tutor vigente que no ha aceptado el aviso en su nombre. Espejo en iOS: Domain/Cuentas/EstadoDelMenor.swift.
 */
enum class EstadoDelMenor { NO_APLICA, SIN_TUTOR, FALTA_AUTORIZACION, AUTORIZADO }
