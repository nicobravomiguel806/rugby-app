package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Puerto del «hoy» civil de la Ciudad de México (P-6). Implementación: :data/cuentas/RelojCivilDelSistema.
 * Espejo en iOS: Domain/Cuentas/RelojCivil.swift.
 */
fun interface RelojCivil {
    fun hoyEnMexico(): FechaCivil
}
