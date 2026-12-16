package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Capturar la fecha de nacimiento de un perfil que no la tiene (D-1, D-3, P-7; CP-222d, CP-233). Valida sin red
 * con el «hoy» de la CDMX y después la guarda en el servidor, que solo la acepta una vez (D-10). Nada se guarda en el
 * dispositivo. Lanza el `ErrorDePerfil` de la validación o del repositorio.
 * Espejo en iOS: Domain/Cuentas/RegistrarFechaDeNacimientoUseCase.swift.
 */
class RegistrarFechaDeNacimientoUseCase(
    private val validador: ValidadorDeFechaDeNacimiento,
    private val repositorio: RepositorioDePerfil,
    private val reloj: RelojCivil,
) {
    suspend fun ejecutar(fecha: FechaCivil?) {
        validador.validar(fecha, reloj.hoyEnMexico())?.let { throw it }
        repositorio.registrarFechaDeNacimiento(fecha ?: throw ErrorDePerfil.FechaObligatoria)
    }
}
