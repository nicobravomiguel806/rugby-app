package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * C-05 · CP-017 y CP-229 (Domain): cómo funciona la cuenta según su edad y su tutela (D-5, D-9, D-11, P-6).
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/EstadoDelMenorTests.swift.
 */
class EstadoDelMenorTest {
    private fun estado(fecha: FechaCivil?, vinculos: List<Vinculo>): EstadoDelMenor {
        val perfil = RepositorioDePerfilFalso(guardado = Perfil("u-1", "Mateo", "H", setOf(TipoDePerfil.FAN), null, fecha))
        val tutela = RepositorioDeTutelaFalso().apply { this.vinculos = vinculos }
        return correr { ObtenerEstadoDelMenorUseCase(perfil, tutela, RelojCivilFijo(hoyDePrueba)).ejecutar() }
    }

    private fun tutor(estado: EstadoDelVinculo) = Vinculo("t-1", "Laura", "H", RolEnVinculo.SOY_MENOR, estado)

    @Test fun `CP-017 menor de 15 sin tutor es SinTutor`() {
        assertEquals(EstadoDelMenor.SIN_TUTOR, estado(fechaDeMenor, emptyList()))
    }

    @Test fun `CP-017 con tutor sin consentimiento es FaltaAutorizacion`() {
        assertEquals(EstadoDelMenor.FALTA_AUTORIZACION, estado(fechaDeMenor, listOf(tutor(EstadoDelVinculo.FALTA_AUTORIZACION))))
    }

    @Test fun `CP-017 con consentimiento es Autorizado`() {
        assertEquals(EstadoDelMenor.AUTORIZADO,
            estado(fechaDeMenor, listOf(tutor(EstadoDelVinculo.FALTA_AUTORIZACION), tutor(EstadoDelVinculo.AUTORIZADO))))
    }

    @Test fun `CP-017 adulto no aplica`() {
        assertEquals(EstadoDelMenor.NO_APLICA, estado(fechaDeAdulto, emptyList()))
    }

    @Test fun `CP-017 sin fecha cuenta como menor sin tutor`() {
        assertEquals(EstadoDelMenor.SIN_TUTOR, estado(null, emptyList()))
    }

    @Test fun `CP-229 el dia que cumple 18 ya no es SinTutor`() {
        assertEquals(EstadoDelMenor.NO_APLICA, estado(FechaCivil(2008, 12, 14), listOf(tutor(EstadoDelVinculo.TERMINADO))))
    }

    @Test fun `CP-229 un vinculo terminado no cuenta como tutor`() {
        assertEquals(EstadoDelMenor.SIN_TUTOR, estado(fechaDeMenor, listOf(tutor(EstadoDelVinculo.TERMINADO))))
    }
}
