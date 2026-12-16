package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Edad y etapa de edad (D-2, D-3, D-9, P-6; domain-model.md §1, «Edad y fecha de nacimiento»). Se cumplen años
 * el día del cumpleaños; quien nació un 29 de febrero los cumple el 1 de marzo en los años no bisiestos. Aritmética
 * entera, sin `LocalDate.plusYears` (que daría el 28 de febrero): la misma regla que `privado.cumpleanos` en SQL y que
 * CalculadoraDeEdad.swift (CP-220). Espejo en iOS: Domain/Cuentas/CalculadoraDeEdad.swift.
 */
enum class EtapaDeEdad {
    /** Menos de 13: sin cuenta propia (C-10). */
    MENOR_DE_13,
    /** De 13 a 17. */
    MENOR,
    /** 18 o más. */
    ADULTO,
}

class CalculadoraDeEdad {
    /** El día en que se cumplen [anios] años. */
    fun cumpleanos(nacimiento: FechaCivil, anios: Int): FechaCivil {
        val anio = nacimiento.anio + anios
        if (nacimiento.mes == 2 && nacimiento.dia == 29 && !FechaCivil.esBisiesto(anio)) return FechaCivil(anio, 3, 1)
        return FechaCivil(anio, nacimiento.mes, nacimiento.dia)
    }

    /** Años cumplidos en [hoy]. */
    fun edad(nacimiento: FechaCivil, hoy: FechaCivil): Int {
        val anios = hoy.anio - nacimiento.anio
        return if (cumpleanos(nacimiento, anios) > hoy) anios - 1 else anios
    }

    /** `null` si no hay fecha (edad desconocida). */
    fun etapa(nacimiento: FechaCivil?, hoy: FechaCivil): EtapaDeEdad? {
        if (nacimiento == null) return null
        if (cumpleanos(nacimiento, EDAD_MINIMA_DE_CUENTA) > hoy) return EtapaDeEdad.MENOR_DE_13
        if (cumpleanos(nacimiento, MAYORIA_DE_EDAD) > hoy) return EtapaDeEdad.MENOR
        return EtapaDeEdad.ADULTO
    }

    companion object {
        const val EDAD_MINIMA_DE_CUENTA = 13
        const val MAYORIA_DE_EDAD = 18
    }
}
