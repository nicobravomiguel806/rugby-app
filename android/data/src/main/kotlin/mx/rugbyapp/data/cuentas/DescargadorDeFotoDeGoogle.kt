package mx.rugbyapp.data.cuentas

import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.engine.okhttp.OkHttp
import io.ktor.client.request.get
import io.ktor.client.statement.readRawBytes
import java.io.IOException
import java.net.URI
import kotlin.coroutines.cancellation.CancellationException
import mx.rugbyapp.domain.cuentas.DescargadorDeFotoDePrecarga
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FotoOriginal

/**
 * C-03 · Baja la foto de Google para la precarga (CA-4, P-5). La URL sale de `user_metadata`, que el cliente puede
 * escribir, así que solo se baja si es `https` y el host es `googleusercontent.com` o uno de sus subdominios; si no, se
 * descarta sin tocar la red. Pide 512 px (`=s512-c`) en lugar de la miniatura de 96 px. La entrega como `FotoOriginal`
 * para que pase por el mismo procesado (recorte, 512 px, JPEG sin metadatos). Es una petición anónima a Google, sin la
 * sesión de Supabase. Espejo en iOS: Data/Cuentas/DescargadorDeFotoDeGoogle.swift.
 */
class DescargadorDeFotoDeGoogle internal constructor(motor: HttpClientEngine?) : DescargadorDeFotoDePrecarga {
    constructor() : this(null)

    private val http: HttpClient by lazy { motor?.let { HttpClient(it) } ?: HttpClient(OkHttp) }

    override suspend fun descargar(url: String): FotoOriginal {
        val destino = urlPermitida(url) ?: throw ErrorDePerfil.FotoNoProcesable
        val respuesta = try {
            http.get(destino)
        } catch (e: CancellationException) {
            throw e
        } catch (e: IOException) {
            throw ErrorDePerfil.SinConexion
        } catch (_: Exception) {
            throw ErrorDePerfil.Desconocido
        }
        if (respuesta.status.value !in 200..299) throw ErrorDePerfil.Desconocido
        val bytes = respuesta.readRawBytes()
        if (bytes.isEmpty()) throw ErrorDePerfil.Desconocido
        return FotoOriginal(bytes)
    }

    internal companion object {
        private val TAMANO = Regex("=s\\d+(-c)?$")

        /** `https` y host `googleusercontent.com` (o subdominio). Cambia el tamaño `=sNN-c` por `=s512-c`. */
        fun urlPermitida(texto: String): String? {
            val uri = runCatching { URI(texto) }.getOrNull() ?: return null
            val host = uri.host?.lowercase() ?: return null
            if (!uri.scheme.equals("https", ignoreCase = true)) return null
            if (host != "googleusercontent.com" && !host.endsWith(".googleusercontent.com")) return null
            if (uri.rawUserInfo != null || uri.port != -1) return null
            val ruta = uri.rawPath.orEmpty().replace(TAMANO, "=s512-c")
            return URI(uri.scheme, null, uri.host, -1, null, null, null).toString() + ruta +
                (uri.rawQuery?.let { "?$it" } ?: "")
        }
    }
}
