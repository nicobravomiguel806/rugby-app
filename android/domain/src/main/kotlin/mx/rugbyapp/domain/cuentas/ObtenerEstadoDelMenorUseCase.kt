package mx.rugbyapp.domain.cuentas

/**
 * C-05 · ¿Cómo funciona la cuenta de la sesión? (D-5, D-9, D-11, P-6; CP-017, CP-229). Adulto → `NO_APLICA`. Menor, o
 * edad desconocida (P-6) → según sus tutores vigentes: ninguno → `SIN_TUTOR` (funciona como Fan); alguno autorizado →
 * `AUTORIZADO`; si no → `FALTA_AUTORIZACION`. Un vínculo terminado no cuenta.
 * Espejo en iOS: Domain/Cuentas/ObtenerEstadoDelMenorUseCase.swift.
 */
class ObtenerEstadoDelMenorUseCase(
    private val perfil: RepositorioDePerfil,
    private val tutela: RepositorioDeTutela,
    private val reloj: RelojCivil,
    private val calculadora: CalculadoraDeEdad = CalculadoraDeEdad(),
) {
    suspend fun ejecutar(): EstadoDelMenor {
        val fecha = perfil.perfilPropio()?.fechaDeNacimiento
        if (calculadora.etapa(fecha, reloj.hoyEnMexico()) == EtapaDeEdad.ADULTO) return EstadoDelMenor.NO_APLICA
        val tutores = tutela.misVinculos().filter { it.rol == RolEnVinculo.SOY_MENOR && it.estado != EstadoDelVinculo.TERMINADO }
        if (tutores.isEmpty()) return EstadoDelMenor.SIN_TUTOR
        return if (tutores.any { it.estado == EstadoDelVinculo.AUTORIZADO }) EstadoDelMenor.AUTORIZADO else EstadoDelMenor.FALTA_AUTORIZACION
    }
}
