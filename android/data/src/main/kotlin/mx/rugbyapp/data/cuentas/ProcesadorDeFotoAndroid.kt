package mx.rugbyapp.data.cuentas

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.Paint
import android.graphics.Rect
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FotoOriginal
import mx.rugbyapp.domain.cuentas.FotoProcesada
import mx.rugbyapp.domain.cuentas.ProcesadorDeFoto
import mx.rugbyapp.domain.cuentas.ValidadorDePerfil

/**
 * C-03 · Procesado de la foto de perfil en el dispositivo (CA-5, ADR 0012). `ImageDecoder` (API 29+) decodifica JPEG,
 * PNG o HEIC con la orientación EXIF aplicada; se recorta automáticamente el cuadrado central (P-4), se reduce (o
 * amplía) a 512 × 512 y SIEMPRE se vuelve a codificar como un JPEG nuevo con `Bitmap.compress`, aunque la original ya
 * fuera JPEG (condición del PO para R-3). Por si el codificador agrega algo, al final se quitan los segmentos APP1 a
 * APP15 y COM: la salida solo conserva JFIF (APP0) y la imagen. La foto original con GPS nunca sale del dispositivo.
 * Espejo en iOS: Data/Cuentas/ProcesadorDeFotoImageIO.swift.
 */
class ProcesadorDeFotoAndroid : ProcesadorDeFoto {
    override fun procesar(foto: FotoOriginal): FotoProcesada {
        val lado = ValidadorDePerfil.LADO_DE_FOTO
        val jpeg = try {
            val orientada = decodificarOrientada(foto.bytes, lado)
            val cuadrada = Bitmap.createBitmap(lado, lado, Bitmap.Config.ARGB_8888)
            val corto = min(orientada.width, orientada.height)
            val x = (orientada.width - corto) / 2
            val y = (orientada.height - corto) / 2
            // Lienzo nuevo con fondo blanco (un PNG transparente no queda negro en el JPEG): no hereda nada de la original.
            Canvas(cuadrada).apply {
                drawColor(Color.WHITE)
                drawBitmap(orientada, Rect(x, y, x + corto, y + corto), Rect(0, 0, lado, lado), Paint(Paint.FILTER_BITMAP_FLAG))
            }
            orientada.recycle()
            val salida = ByteArrayOutputStream()
            check(cuadrada.compress(Bitmap.CompressFormat.JPEG, CALIDAD, salida)) { "compress falló" }
            cuadrada.recycle()
            quitarSegmentosDeMetadatos(salida.toByteArray())
        } catch (e: Exception) {
            null
        } ?: throw ErrorDePerfil.FotoNoProcesable
        return FotoProcesada(jpeg)
    }

    /** Decodifica sin pasar del tamaño necesario: el lado corto queda en `ladoMinimo` o más (no decodifica 48 MP enteros). */
    private fun decodificarOrientada(bytes: ByteArray, ladoMinimo: Int): Bitmap =
        ImageDecoder.decodeBitmap(ImageDecoder.createSource(ByteBuffer.wrap(bytes))) { decodificador, info, _ ->
            decodificador.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val ancho = info.size.width
            val alto = info.size.height
            val corto = min(ancho, alto)
            if (corto > ladoMinimo) {
                val escala = ladoMinimo.toDouble() / corto
                decodificador.setTargetSize(
                    max(ladoMinimo, ceil(ancho * escala).toInt()),
                    max(ladoMinimo, ceil(alto * escala).toInt()),
                )
            }
        }

    companion object {
        /** Calidad del JPEG de salida. Con 512 px la foto pesa decenas de KB. */
        const val CALIDAD = 85

        /**
         * Recorre los segmentos del JPEG hasta el inicio de la imagen (SOS) y quita APP1…APP15 (EXIF, XMP, ICC, IPTC…)
         * y COM. `null` si el JPEG está mal formado. Mismo algoritmo que en iOS.
         */
        fun quitarSegmentosDeMetadatos(jpeg: ByteArray): ByteArray? {
            fun b(i: Int) = jpeg[i].toInt() and 0xFF
            if (jpeg.size < 4 || b(0) != 0xFF || b(1) != 0xD8) return null
            val salida = ByteArrayOutputStream().apply { write(jpeg, 0, 2) }
            var i = 2
            while (i + 4 <= jpeg.size) {
                if (b(i) != 0xFF) return null
                val marcador = b(i + 1)
                if (marcador == 0xDA) { // SOS: de aquí al final son los datos de la imagen.
                    salida.write(jpeg, i, jpeg.size - i)
                    return salida.toByteArray()
                }
                val longitud = (b(i + 2) shl 8) or b(i + 3)
                val fin = i + 2 + longitud
                if (longitud < 2 || fin > jpeg.size) return null
                val esMetadato = marcador in 0xE1..0xEF || marcador == 0xFE
                if (!esMetadato) salida.write(jpeg, i, fin - i)
                i = fin
            }
            return null
        }
    }
}
