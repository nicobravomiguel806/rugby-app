package mx.rugbyapp.domain.cuentas

/**
 * C-05 · D-6 / P-4: el tutor vigente aprueba la foto del menor; desde entonces también la ve el staff de su equipo
 * (CP-232). Espejo en iOS: Domain/Cuentas/AprobarFotoDelMenorUseCase.swift.
 */
class AprobarFotoDelMenorUseCase(private val repositorio: RepositorioDeTutela) {
    suspend fun ejecutar(menorId: String) = repositorio.aprobarFoto(menorId)
}
