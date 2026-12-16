package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Fecha civil (año, mes y día) sin zona horaria ni hora: la fecha de nacimiento y el «hoy» de la Ciudad de
 * México (domain-model.md §1, «Edad y fecha de nacimiento»). Sin `java.time`: la zona horaria solo entra en Data
 * (`RelojCivilDelSistema`). Espejo en iOS: Domain/Cuentas/FechaCivil.swift.
 */
data class FechaCivil(val anio: Int, val mes: Int, val dia: Int) : Comparable<FechaCivil> {
    override fun compareTo(other: FechaCivil): Int = compareValuesBy(this, other, { it.anio }, { it.mes }, { it.dia })

    /** El día existe en el calendario (sin 30 de febrero ni mes 13). */
    val esValida: Boolean get() = mes in 1..12 && dia >= 1 && dia <= diasDelMes(mes, anio)

    /** «AAAA-MM-DD», el formato de `date` en PostgreSQL. */
    override fun toString(): String =
        "${anio.toString().padStart(4, '0')}-${mes.toString().padStart(2, '0')}-${dia.toString().padStart(2, '0')}"

    companion object {
        /** Calendario gregoriano. */
        fun esBisiesto(anio: Int): Boolean = (anio % 4 == 0 && anio % 100 != 0) || anio % 400 == 0

        fun diasDelMes(mes: Int, anio: Int): Int = when (mes) {
            2 -> if (esBisiesto(anio)) 29 else 28
            4, 6, 9, 11 -> 30
            else -> 31
        }

        /** Lee «AAAA-MM-DD» (lo que devuelve el servidor). `null` si no tiene ese formato o el día no existe. */
        fun desdeISO(texto: String): FechaCivil? {
            val partes = texto.split("-")
            if (partes.size != 3 || partes[0].length != 4 || partes[1].length != 2 || partes[2].length != 2) return null
            if (partes.any { p -> p.any { !it.isDigit() || it !in '0'..'9' } }) return null
            val fecha = FechaCivil(partes[0].toInt(), partes[1].toInt(), partes[2].toInt())
            return if (fecha.esValida) fecha else null
        }
    }
}
