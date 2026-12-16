package mx.rugbyapp.domain.cuentas

import kotlin.coroutines.cancellation.CancellationException

/** C-05 · Resultado del candado de la fecha de nacimiento. */
enum class EstadoDeLaFecha { LISTA, HAY_QUE_PEDIRLA, SIN_CONEXION }

/**
 * C-05 · Candado de D-1: un perfil sin fecha de nacimiento no entra a la app hasta capturarla (C-05 §3.8). Va después
 * del candado de perfil de C-03. Con fecha guarda la marca de perfil confirmado; si la consulta falla (sin red o error
 * del servidor), entra solo con la marca de ese usuario, que solo existe si el perfil ya tenía fecha (CP-222c).
 * Espejo en iOS: Domain/Cuentas/HayQuePedirLaFechaDeNacimientoUseCase.swift.
 */
class HayQuePedirLaFechaDeNacimientoUseCase(
    private val repositorio: RepositorioDePerfil,
    private val marca: MarcaDePerfilConfirmado,
) {
    suspend fun ejecutar(usuarioId: String): EstadoDeLaFecha {
        val perfil = try {
            repositorio.perfilPropio()
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            return if (marca.existe(usuarioId)) EstadoDeLaFecha.LISTA else EstadoDeLaFecha.SIN_CONEXION
        }
        if (perfil?.fechaDeNacimiento == null) return EstadoDeLaFecha.HAY_QUE_PEDIRLA
        marca.guardar(usuarioId)
        return EstadoDeLaFecha.LISTA
    }
}
