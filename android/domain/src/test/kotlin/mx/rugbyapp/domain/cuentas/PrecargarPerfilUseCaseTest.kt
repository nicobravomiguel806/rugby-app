package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * C-03 · Precarga del perfil (CA-2, CA-4, P-5) y CP-171c. Regla «Nombre y apellidos del perfil» de domain-model.md §1.
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/PrecargarPerfilUseCaseTests.swift.
 */
class PrecargarPerfilUseCaseTest {
    private val precargar = PrecargarPerfilUseCase()
    private val fan = setOf(TipoDePerfil.FAN)

    @Test fun `CP-171c Google con nombre y apellidos por separado y foto`() {
        val sesion = Sesion(
            "u-1", "a@b.mx", nombre = "Daniela Pérez López", nombreDePila = "Daniela", apellidos = "Pérez López",
            urlDeFoto = "https://lh3.googleusercontent.com/a/foto",
        )
        assertEquals(
            DatosDePerfilPrecargados("Daniela", "Pérez López", fan, "https://lh3.googleusercontent.com/a/foto"),
            precargar.ejecutar(sesion),
        )
    }

    @Test fun `CP-171c solo el nombre completo va entero a Nombre sin partirlo`() {
        val sesion = Sesion("u-1", "a@b.mx", nombre = " María José de la Cruz ")
        assertEquals(DatosDePerfilPrecargados("María José de la Cruz", "", fan, null), precargar.ejecutar(sesion))
    }

    @Test fun `CP-171c solo nombre de pila deja Apellidos vacio`() {
        val sesion = Sesion("u-1", null, nombre = "Daniela", nombreDePila = "Daniela")
        assertEquals("Daniela", precargar.ejecutar(sesion).nombre)
        assertEquals("", precargar.ejecutar(sesion).apellidos)
    }

    @Test fun `CP-171c sin nombre queda vacio y Fan marcado`() {
        assertEquals(DatosDePerfilPrecargados("", "", fan, null), precargar.ejecutar(Sesion("u-1", "a@b.mx")))
    }
}
