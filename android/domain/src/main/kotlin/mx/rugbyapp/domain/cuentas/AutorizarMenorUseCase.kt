package mx.rugbyapp.domain.cuentas

/**
 * C-05 · El tutor acepta el aviso de privacidad vigente en nombre del menor (D-11; CP-227, CP-233d). Manda la versión
 * vigente de Domain; el servidor la vuelve a exigir y sella tutor y fecha. `false` si ya estaba aceptado.
 * Espejo en iOS: Domain/Cuentas/AutorizarMenorUseCase.swift.
 */
class AutorizarMenorUseCase(
    private val repositorio: RepositorioDeTutela,
    private val versionVigente: String = AvisoDePrivacidad.VERSION_VIGENTE,
) {
    suspend fun ejecutar(menorId: String): Boolean = repositorio.autorizar(menorId, versionVigente)
}
