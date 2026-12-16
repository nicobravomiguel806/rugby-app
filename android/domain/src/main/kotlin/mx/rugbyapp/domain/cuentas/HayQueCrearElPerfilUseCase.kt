package mx.rugbyapp.domain.cuentas

import kotlin.coroutines.cancellation.CancellationException

/**
 * C-03 · Candado de CA-7 (P-2): sin perfil no se entra a la app. Pregunta al servidor: con perfil guarda la marca y da
 * `LISTO`; sin perfil, `HAY_QUE_CREARLO`. Si la consulta falla (sin red o error del servidor), entra solo si este
 * dispositivo ya confirmó el perfil de ese usuario; si no, `SIN_CONEXION` (domain-model.md §1, «Perfil sin conexión»).
 * C-05 · La marca solo se guarda si el perfil tiene fecha de nacimiento (CP-222c); el perfil sin fecha sigue `LISTO`
 * aquí y lo detiene después `HayQuePedirLaFechaDeNacimientoUseCase`.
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
        if (perfil.fechaDeNacimiento != null) marca.guardar(usuarioId)
        return EstadoDelPerfil.LISTO
    }
}
