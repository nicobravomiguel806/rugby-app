package mx.rugbyapp.domain.cuentas

import kotlin.coroutines.cancellation.CancellationException

/**
 * C-03 · Crear el perfil, todo o nada (CA-1, CA-5, CA-8, CA-9; domain-model.md §1). Orden fijo (C-03 §3.2):
 * 1. valida (sin red); 2. si ya hay perfil, lo devuelve sin subir nada; 3. procesa y sube la foto; 4. llama a la RPC.
 * Si la RPC falla, intenta borrar la foto subida y propaga el error original. Si otro dispositivo ganó, borra la foto
 * propia (si no es la guardada) y devuelve el perfil existente. En los dos resultados guarda la marca de P-2.
 * C-05 · Valida también la fecha de nacimiento (D-1, D-3) y Médico solo para adultos (D-13) con el «hoy» de la CDMX, y
 * la marca solo se guarda si el perfil tiene fecha (CP-222c).
 * Espejo en iOS: Domain/Cuentas/CrearPerfilUseCase.swift.
 */
class CrearPerfilUseCase(
    private val validador: ValidadorDePerfil,
    private val procesador: ProcesadorDeFoto,
    private val repositorio: RepositorioDePerfil,
    private val marca: MarcaDePerfilConfirmado,
    private val reloj: RelojCivil,
) {
    /** Lanza `ErroresDeValidacionDePerfil`, o el `ErrorDePerfil` del procesador o del repositorio. */
    suspend fun ejecutar(datos: DatosDePerfil): ResultadoDeCrearPerfil {
        val errores = validador.validar(datos, reloj.hoyEnMexico())
        if (errores.isNotEmpty()) throw ErroresDeValidacionDePerfil(errores)

        repositorio.perfilPropio()?.let { existente ->
            guardarMarca(existente)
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

        guardarMarca(guardado.perfil)
        if (!guardado.creado) {
            if (ruta != null && ruta != guardado.perfil.rutaDeFoto) intentarBorrar(ruta)
            return ResultadoDeCrearPerfil.YaExistia(guardado.perfil)
        }
        return ResultadoDeCrearPerfil.Creado(guardado.perfil)
    }

    /** C-05 · Sin fecha no hay marca: el arranque sin red no debe saltarse la pantalla de la fecha. */
    private suspend fun guardarMarca(perfil: Perfil) {
        if (perfil.fechaDeNacimiento != null) marca.guardar(perfil.usuarioId)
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
