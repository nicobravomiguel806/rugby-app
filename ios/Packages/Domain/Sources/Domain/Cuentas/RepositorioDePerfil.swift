// C-03 · Puerto del perfil en el servidor (RPC `crear_perfil`, tablas `profiles` y `profile_types`, bucket `avatars`).
// Actúa siempre sobre el usuario de la sesión: el servidor usa `auth.uid()`. Implementación (Fase 2):
// Data/Cuentas/RepositorioDePerfilSupabase. Espejo en Android: domain/.../cuentas/RepositorioDePerfil.kt.

public protocol RepositorioDePerfil: Sendable {
    /// El perfil del usuario de la sesión, o `nil` si no existe.
    func perfilPropio() async throws -> Perfil?
    /// Sube la foto ya procesada y devuelve su ruta «<uid>/<uuid>.jpg».
    func subirFoto(_ foto: FotoProcesada) async throws -> String
    /// Crea el perfil en una transacción (todo o nada). Si ya existía, lo devuelve con `creado = false`.
    func crearPerfil(_ datos: DatosDePerfilNormalizados, rutaDeFoto: String?) async throws -> PerfilGuardado
    func borrarFoto(ruta: String) async throws
}
