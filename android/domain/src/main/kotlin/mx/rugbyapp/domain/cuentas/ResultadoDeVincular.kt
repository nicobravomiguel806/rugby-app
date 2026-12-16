package mx.rugbyapp.domain.cuentas

import java.time.Instant

/**
 * C-05 · Respuestas del servidor al generar y al canjear un código (D-4, P-11). `vence` es la hora del servidor.
 * Espejo en iOS: Domain/Cuentas/ResultadoDeVincular.swift.
 */
data class CodigoGenerado(val codigo: CodigoDeVinculo, val vence: Instant)

sealed class ResultadoDeVincular {
    abstract val vinculo: Vinculo
    data class Vinculados(override val vinculo: Vinculo) : ResultadoDeVincular()
    /** Ya estaban vinculados (reintento tras perder la respuesta, CP-225g / CP-233c). También es un éxito. */
    data class YaVinculados(override val vinculo: Vinculo) : ResultadoDeVincular()
}
