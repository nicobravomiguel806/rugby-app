package mx.rugbyapp.data.cuentas

import java.time.Clock
import java.time.LocalDate
import java.time.ZoneId
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.RelojCivil

/**
 * C-05 · El «hoy» civil de la Ciudad de México (P-6): la misma fecha que usa el servidor (`privado.hoy_en_mexico()`),
 * sin importar la zona horaria del teléfono. Espejo en iOS: Data/Cuentas/RelojCivilDelSistema.swift.
 */
class RelojCivilDelSistema internal constructor(private val reloj: Clock) : RelojCivil {
    constructor() : this(Clock.systemUTC())

    override fun hoyEnMexico(): FechaCivil {
        val hoy = LocalDate.now(reloj.withZone(ZONA))
        return FechaCivil(hoy.year, hoy.monthValue, hoy.dayOfMonth)
    }

    internal companion object {
        val ZONA: ZoneId = ZoneId.of("America/Mexico_City")
    }
}
