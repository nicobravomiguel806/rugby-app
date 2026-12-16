package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Mis vínculos de tutela, siempre del servidor (D-12: dos dispositivos ven lo mismo, sin caché local).
 * Espejo en iOS: Domain/Cuentas/ObtenerMisVinculosUseCase.swift.
 */
class ObtenerMisVinculosUseCase(private val repositorio: RepositorioDeTutela) {
    suspend fun ejecutar(): List<Vinculo> = repositorio.misVinculos()
}
