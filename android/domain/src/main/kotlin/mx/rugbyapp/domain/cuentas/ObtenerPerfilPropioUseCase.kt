package mx.rugbyapp.domain.cuentas

/** C-03 · El perfil del usuario de la sesión, o `null`. Espejo en iOS: Domain/Cuentas/ObtenerPerfilPropioUseCase.swift. */
class ObtenerPerfilPropioUseCase(private val repositorio: RepositorioDePerfil) {
    suspend fun ejecutar(): Perfil? = repositorio.perfilPropio()
}
