package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Pedir el código de vínculo al servidor (D-4, P-11): si ya hay uno vigente, el servidor devuelve ese. No se
 * guarda en el dispositivo (C-05 §3.6). Espejo en iOS: Domain/Cuentas/GenerarCodigoDeVinculoUseCase.swift.
 */
class GenerarCodigoDeVinculoUseCase(private val repositorio: RepositorioDeTutela) {
    suspend fun ejecutar(): CodigoGenerado = repositorio.generarCodigo()
}
