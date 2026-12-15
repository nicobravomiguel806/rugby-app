package mx.rugbyapp.domain.cuentas

/**
 * C-03 · P-2: marca local «este usuario ya tiene perfil», para entrar sin red. Solo guarda el id del usuario, ningún
 * dato personal, y se borra al cerrar sesión (domain-model.md §1, «Perfil sin conexión»). Guardarla o borrarla nunca
 * falla hacia afuera. Implementación (Fase 2): :data/cuentas/AlmacenDeMarcaDePerfil.
 * Espejo en iOS: Domain/Cuentas/MarcaDePerfilConfirmado.swift.
 */
interface MarcaDePerfilConfirmado {
    suspend fun guardar(usuarioId: String)
    suspend fun existe(usuarioId: String): Boolean
    suspend fun borrar()
}

/** No guarda nada. Es el valor por defecto de `CerrarSesionUseCase` para no romper a los llamadores de C-02. */
object MarcaDePerfilNula : MarcaDePerfilConfirmado {
    override suspend fun guardar(usuarioId: String) {}
    override suspend fun existe(usuarioId: String) = false
    override suspend fun borrar() {}
}
