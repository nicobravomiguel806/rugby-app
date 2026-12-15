package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * C-03 Fase 2 · Fotos fuera de la creación: la precarga de Google (§3.6: sin red el campo queda vacío y no bloquea) y la
 * foto de «Mi perfil» (se descarga con la sesión, CA-6). Mismos casos que
 * ios/Packages/Domain/Tests/DomainTests/FotosDePerfilUseCaseTests.swift.
 */
class FotosDePerfilUseCaseTest {
    private class DescargadorFalso(var resultado: Result<FotoOriginal>) : DescargadorDeFotoDePrecarga {
        val urls = mutableListOf<String>()
        override suspend fun descargar(url: String): FotoOriginal {
            urls += url
            return resultado.getOrThrow()
        }
    }

    private class LectorFalso(var resultado: Result<ByteArray>) : LectorDeFotoDePerfil {
        val rutas = mutableListOf<String>()
        override suspend fun leer(ruta: String): ByteArray {
            rutas += ruta
            return resultado.getOrThrow()
        }
    }

    @Test fun `CP-171c la foto de la precarga se descarga como FotoOriginal`() = correr {
        val foto = FotoOriginal(BytesDePrueba.jpeg)
        val descargador = DescargadorFalso(Result.success(foto))

        val resultado = DescargarFotoDePrecargaUseCase(descargador).ejecutar("https://lh3.googleusercontent.com/a/x")

        assertEquals(foto, resultado)
        assertEquals(listOf("https://lh3.googleusercontent.com/a/x"), descargador.urls)
    }

    @Test fun `CP-171c sin URL no descarga nada`() = correr {
        val descargador = DescargadorFalso(Result.failure(ErrorDePerfil.Desconocido))

        val resultado = DescargarFotoDePrecargaUseCase(descargador).ejecutar(null)

        assertNull(resultado)
        assertEquals(emptyList<String>(), descargador.urls)
    }

    @Test fun `CP-171c sin red la precarga queda vacia y no bloquea`() = correr {
        val resultado = DescargarFotoDePrecargaUseCase(DescargadorFalso(Result.failure(ErrorDePerfil.SinConexion)))
            .ejecutar("https://lh3.googleusercontent.com/a/x")

        assertNull(resultado)
    }

    @Test fun `CP-178 la foto de Mi perfil se lee con su ruta`() = correr {
        val lector = LectorFalso(Result.success(byteArrayOf(1, 2, 3)))

        val bytes = LeerFotoDePerfilUseCase(lector).ejecutar("u-1/foto-1.jpg")

        assertArrayEquals(byteArrayOf(1, 2, 3), bytes)
        assertEquals(listOf("u-1/foto-1.jpg"), lector.rutas)
    }

    @Test fun `CP-178 sin red Mi perfil se muestra sin foto`() = correr {
        val bytes = LeerFotoDePerfilUseCase(LectorFalso(Result.failure(ErrorDePerfil.SinConexion))).ejecutar("u-1/foto-1.jpg")

        assertNull(bytes)
    }
}
