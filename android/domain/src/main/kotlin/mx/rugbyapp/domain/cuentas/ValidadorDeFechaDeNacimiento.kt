package mx.rugbyapp.domain.cuentas

/**
 * C-05 · La fecha de nacimiento que se captura (D-1, D-3, P-7; domain-model.md §1): obligatoria, no futura, desde el
 * 1 de enero de 1900 y con 13 años o más. Espejo en iOS: Domain/Cuentas/ValidadorDeFechaDeNacimiento.swift.
 */
class ValidadorDeFechaDeNacimiento(private val calculadora: CalculadoraDeEdad = CalculadoraDeEdad()) {
    /** El primer error, en orden: obligatoria, fuera de rango (o día inexistente), futura, menor de 13. `null` si es válida. */
    fun validar(fecha: FechaCivil?, hoy: FechaCivil): ErrorDePerfil? = when {
        fecha == null -> ErrorDePerfil.FechaObligatoria
        !fecha.esValida || fecha < FECHA_MINIMA -> ErrorDePerfil.FechaFueraDeRango
        fecha > hoy -> ErrorDePerfil.FechaFutura
        calculadora.etapa(fecha, hoy) == EtapaDeEdad.MENOR_DE_13 -> ErrorDePerfil.MenorDe13
        else -> null
    }

    companion object {
        val FECHA_MINIMA = FechaCivil(1900, 1, 1)
    }
}
