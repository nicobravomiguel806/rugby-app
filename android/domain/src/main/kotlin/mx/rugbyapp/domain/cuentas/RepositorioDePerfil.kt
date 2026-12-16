package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Puerto del perfil en el servidor (RPC `crear_perfil`, tablas `profiles` y `profile_types`, bucket `avatars`).
 * Actúa siempre sobre el usuario de la sesión: el servidor usa `auth.uid()`. Implementación (Fase 2):
 * :data/cuentas/RepositorioDePerfilSupabase. Espejo en iOS: Domain/Cuentas/RepositorioDePerfil.swift.
 */
interface RepositorioDePerfil {
    /** El perfil del usuario de la sesión, o `null` si no existe. */
    suspend fun perfilPropio(): Perfil?
    /** Sube la foto ya procesada y devuelve su ruta «<uid>/<uuid>.jpg». */
    suspend fun subirFoto(foto: FotoProcesada): String
    /** Crea el perfil en una transacción (todo o nada). Si ya existía, lo devuelve con `creado = false`. */
    suspend fun crearPerfil(datos: DatosDePerfilNormalizados, rutaDeFoto: String?): PerfilGuardado
    suspend fun borrarFoto(ruta: String)
    /**
     * C-05 · Guarda la fecha de un perfil que no la tiene (RPC `registrar_fecha_de_nacimiento`). Repetir con la misma
     * fecha no cambia nada; con otra lanza `ErrorDePerfil.FechaYaRegistrada` (D-10).
     */
    suspend fun registrarFechaDeNacimiento(fecha: FechaCivil)
}
