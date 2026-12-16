package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Un vínculo de tutela visto desde la cuenta de la sesión (domain-model.md §1, «Tutela» y «Fin de la tutela»).
 * Espejo en iOS: Domain/Cuentas/Vinculo.swift.
 */
/** Mi papel en el vínculo. */
enum class RolEnVinculo { SOY_TUTOR, SOY_MENOR }

enum class EstadoDelVinculo {
    /** Vinculados, pero el tutor no ha aceptado el aviso en nombre del menor (D-11). */
    FALTA_AUTORIZACION,
    AUTORIZADO,
    /** El menor cumplió 18 (D-9): el tutor ya no ve sus datos. */
    TERMINADO,
}

/**
 * [nombre] y [apellidos] vacíos si el servidor ya no deja verlos (el menor cumplió 18). [fechaDeNacimiento] es la del
 * menor, solo cuando soy su tutor vigente (para mostrar su edad); `null` en los demás casos.
 */
data class Vinculo(
    val otraPersonaId: String,
    val nombre: String,
    val apellidos: String,
    val rol: RolEnVinculo,
    val estado: EstadoDelVinculo,
    val fechaDeNacimiento: FechaCivil? = null,
)
