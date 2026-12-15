package mx.rugbyapp.domain.cuentas

import kotlin.coroutines.cancellation.CancellationException

/**
 * C-03 · Crear el perfil, todo o nada (CA-1, CA-5, CA-8, CA-9; domain-model.md §1). Orden fijo (C-03 §3.2):
 * 1. valida (sin red); 2. si ya hay perfil, lo devuelve sin subir nada; 3. procesa y sube la foto; 4. llama a la RPC.
 * Si la RPC falla, intenta borrar la foto subida y propaga el error original. Si otro dispositivo ganó, borra la foto
 * propia (si no es la guardada) y devuelve el perfil existente. En los dos resultados guarda la marca de P-2.
 * Espejo en iOS: Domain/Cuentas/CrearPerfilUseCase.swift.
 */
class CrearPerfilUseCase(
    private val validador: ValidadorDePerfil,
    private val procesador: ProcesadorDeFoto,
    private val repositorio: RepositorioDePerfil,
    private val marca: MarcaDePerfilConfirmado,
) {
    /** Lanza `ErroresDeValidacionDePerfil`, o el `ErrorDePerfil` del procesador o del repositorio. */
    suspend fun ejecutar(datos: DatosDePerfil): ResultadoDeCrearPerfil {
        val errores = validador.validar(datos)
        if (errores.isNotEmpty()) throw ErroresDeValidacionDePerfil(errores)

        repositorio.perfilPropio()?.let { existente ->
            marca.guardar(existente.usuarioId)
            return ResultadoDeCrearPerfil.YaExistia(existente)
        }

        val ruta = datos.foto?.let { repositorio.subirFoto(procesador.procesar(it)) }

        val guardado = try {
            repositorio.crearPerfil(validador.normalizar(datos), ruta)
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            if (ruta != null) intentarBorrar(ruta)
            throw e
        }

        marca.guardar(guardado.perfil.usuarioId)
        if (!guardado.creado) {
            if (ruta != null && ruta != guardado.perfil.rutaDeFoto) intentarBorrar(ruta)
            return ResultadoDeCrearPerfil.YaExistia(guardado.perfil)
        }
        return ResultadoDeCrearPerfil.Creado(guardado.perfil)
    }

    private suspend fun intentarBorrar(ruta: String) {
        try {
            repositorio.borrarFoto(ruta)
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            // Se descarta: llega el error original o el perfil existente (R-2: la foto queda huérfana, solo la ve él).
        }
    }
}
