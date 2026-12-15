package mx.rugbyapp.domain.cuentas

/**
 * C-05 · El tutor vigente corrige la fecha de nacimiento del menor (D-10, P-8; CP-231). Valida sin red con la misma
 * regla que la captura (mínimo 13 años): esos errores llegan como `ErrorDePerfil`. El servidor exige que sea su tutor
 * vigente (`ErrorDeTutela.NoEresTutor`). Si con la fecha nueva el menor resulta adulto, la tutela termina sola.
 * Espejo en iOS: Domain/Cuentas/CorregirFechaDelMenorUseCase.swift.
 */
class CorregirFechaDelMenorUseCase(
    private val validador: ValidadorDeFechaDeNacimiento,
    private val repositorio: RepositorioDeTutela,
    private val reloj: RelojCivil,
) {
    suspend fun ejecutar(menorId: String, fecha: FechaCivil) {
        validador.validar(fecha, reloj.hoyEnMexico())?.let { throw it }
        repositorio.corregirFecha(menorId, fecha)
    }
}
