package mx.rugbyapp.domain.cuentas

import kotlin.coroutines.cancellation.CancellationException

/**
 * C-03 · Candado de CA-7 (P-2): sin perfil no se entra a la app. Pregunta al servidor: con perfil guarda la marca y da
 * `LISTO`; sin perfil, `HAY_QUE_CREARLO`. Si la consulta falla (sin red o error del servidor), entra solo si este
 * dispositivo ya confirmó el perfil de ese usuario; si no, `SIN_CONEXION` (domain-model.md §1, «Perfil sin conexión»).
 * Espejo en iOS: Domain/Cuentas/HayQueCrearElPerfilUseCase.swift.
 */
class HayQueCrearElPerfilUseCase(
    private val repositorio: RepositorioDePerfil,
    private val marca: MarcaDePerfilConfirmado,
) {
    suspend fun ejecutar(usuarioId: String): EstadoDelPerfil {
        val perfil = try {
            repositorio.perfilPropio()
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            return if (marca.existe(usuarioId)) EstadoDelPerfil.LISTO else EstadoDelPerfil.SIN_CONEXION
        }
        if (perfil == null) return EstadoDelPerfil.HAY_QUE_CREARLO
        marca.guardar(usuarioId)
        return EstadoDelPerfil.LISTO
    }
}
