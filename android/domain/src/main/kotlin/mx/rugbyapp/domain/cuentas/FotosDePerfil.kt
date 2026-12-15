package mx.rugbyapp.domain.cuentas

/**
 * C-03 Fase 2 · Fotos fuera de la creación del perfil. Espejo en iOS: Domain/Cuentas/FotosDePerfil.swift.
 * - Precarga (CA-4, P-5): la foto de Google llega como URL en la sesión y Data la baja (solo https de
 *   googleusercontent.com) como `FotoOriginal`, para que pase por el mismo procesado. Sin red, el campo queda vacío y
 *   no bloquea (§3.6).
 * - «Mi perfil» (P-6): la foto se descarga del bucket privado con la sesión, nunca con una URL pública (CA-6, ADR 0012).
 */
interface DescargadorDeFotoDePrecarga {
    suspend fun descargar(url: String): FotoOriginal
}

interface LectorDeFotoDePerfil {
    /** Los bytes del JPEG guardado en «<uid>/<uuid>.jpg». */
    suspend fun leer(ruta: String): ByteArray
}

class DescargarFotoDePrecargaUseCase(private val descargador: DescargadorDeFotoDePrecarga) {
    /** `null` si no hay URL o si no se pudo bajar: la precarga nunca bloquea (§3.6). */
    suspend fun ejecutar(url: String?): FotoOriginal? {
        if (url == null) return null
        return try {
            descargador.descargar(url)
        } catch (e: kotlin.coroutines.cancellation.CancellationException) {
            throw e
        } catch (_: Exception) {
            null
        }
    }
}

class LeerFotoDePerfilUseCase(private val lector: LectorDeFotoDePerfil) {
    /** `null` si no se pudo leer (sin red): «Mi perfil» se muestra sin foto. */
    suspend fun ejecutar(ruta: String): ByteArray? = try {
        lector.leer(ruta)
    } catch (e: kotlin.coroutines.cancellation.CancellationException) {
        throw e
    } catch (_: Exception) {
        null
    }
}
