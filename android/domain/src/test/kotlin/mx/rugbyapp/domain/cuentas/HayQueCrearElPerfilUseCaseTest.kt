package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * C-03 · CP-177a-d: sin perfil no se entra a la app (CA-7) y el arranque sin red (P-2).
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/HayQueCrearElPerfilUseCaseTests.swift.
 */
class HayQueCrearElPerfilUseCaseTest {
    private val perfil = Perfil("u-1", "Ana", "Ruiz", setOf(TipoDePerfil.FAN), null, fechaDeAdulto)

    @Test fun `CP-177a tras aceptar el aviso una cuenta nueva tiene que crear el perfil`() {
        val estado = correr { HayQueCrearElPerfilUseCase(RepositorioDePerfilFalso(), MarcaDePerfilFalsa()).ejecutar("u-1") }
        assertEquals(EstadoDelPerfil.HAY_QUE_CREARLO, estado)
    }

    @Test fun `CP-177b al arrancar con sesion y sin perfil hay que crearlo`() {
        val marca = MarcaDePerfilFalsa()
        val estado = correr { HayQueCrearElPerfilUseCase(RepositorioDePerfilFalso(), marca).ejecutar("u-1") }
        assertEquals(EstadoDelPerfil.HAY_QUE_CREARLO, estado)
        assertNull(marca.usuarioId)
    }

    @Test fun `CP-177c con perfil esta listo y guarda la marca`() {
        val marca = MarcaDePerfilFalsa()
        val estado = correr { HayQueCrearElPerfilUseCase(RepositorioDePerfilFalso(guardado = perfil), marca).ejecutar("u-1") }
        assertEquals(EstadoDelPerfil.LISTO, estado)
        assertEquals("u-1", marca.usuarioId)
    }

    @Test fun `CP-177d sin red con la marca de ese usuario esta listo`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorAlConsultar = ErrorDePerfil.SinConexion }
        val estado = correr { HayQueCrearElPerfilUseCase(repositorio, MarcaDePerfilFalsa("u-1")).ejecutar("u-1") }
        assertEquals(EstadoDelPerfil.LISTO, estado)
    }

    @Test fun `CP-177d sin red sin marca o con la de otro usuario es SinConexion`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorAlConsultar = ErrorDePerfil.SinConexion }
        for (marca in listOf(MarcaDePerfilFalsa(), MarcaDePerfilFalsa("u-2"))) {
            assertEquals(EstadoDelPerfil.SIN_CONEXION, correr { HayQueCrearElPerfilUseCase(repositorio, marca).ejecutar("u-1") })
        }
    }

    @Test fun `CP-177d un error del servidor se trata igual que sin red`() {
        val repositorio = RepositorioDePerfilFalso().apply { errorAlConsultar = ErrorDePerfil.Desconocido }
        assertEquals(EstadoDelPerfil.SIN_CONEXION, correr { HayQueCrearElPerfilUseCase(repositorio, MarcaDePerfilFalsa()).ejecutar("u-1") })
        assertEquals(EstadoDelPerfil.LISTO, correr { HayQueCrearElPerfilUseCase(repositorio, MarcaDePerfilFalsa("u-1")).ejecutar("u-1") })
    }

    @Test fun `CP-177 obtener perfil propio devuelve el del servidor`() {
        assertEquals(perfil, correr { ObtenerPerfilPropioUseCase(RepositorioDePerfilFalso(guardado = perfil)).ejecutar() })
        assertNull(correr { ObtenerPerfilPropioUseCase(RepositorioDePerfilFalso()).ejecutar() })
    }
}
