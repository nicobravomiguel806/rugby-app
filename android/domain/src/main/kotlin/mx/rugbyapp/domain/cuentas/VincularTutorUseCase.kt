package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Vincular al tutor y al menor con un código (D-4, D-8, P-2; CP-225, CP-233). Orden (C-05 §3.2):
 * 1. normaliza y valida el formato sin red (`FormatoInvalido`, no gasta intentos); 2. el servidor canjea el código y
 * responde ya traducido; 3. devuelve `Vinculados` o `YaVinculados` (reintento tras perder la respuesta).
 * Espejo en iOS: Domain/Cuentas/VincularTutorUseCase.swift.
 */
class VincularTutorUseCase(private val repositorio: RepositorioDeTutela) {
    /** Lanza `ErrorDeTutela`. */
    suspend fun ejecutar(codigoEscrito: String): ResultadoDeVincular =
        repositorio.vincular(CodigoDeVinculo.desde(codigoEscrito))
}
