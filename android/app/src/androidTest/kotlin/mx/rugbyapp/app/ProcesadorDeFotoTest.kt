package mx.rugbyapp.app

import android.graphics.BitmapFactory
import android.graphics.Color
import android.media.ExifInterface
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.ByteArrayInputStream
import mx.rugbyapp.data.cuentas.ProcesadorDeFotoAndroid
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FormatoDeFoto
import mx.rugbyapp.domain.cuentas.FotoOriginal
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * C-03 · CP-172c-f: la foto procesada es un JPEG nuevo de 512 × 512, del cuadrado central y sin metadatos. Necesita el
 * SDK real (`ImageDecoder`, `Bitmap.compress`). Fotos de prueba en androidTest/assets (las mismas que iOS):
 * `foto-con-gps.jpg` y `.heic` (800 × 600 con GPS, EXIF y TIFF; bandas roja | verde | azul de 100 | 600 | 100 px) y
 * `foto-vertical.png` (300 × 500; bandas arriba roja y abajo azul de 100 px).
 * Espejo en iOS: ios/Packages/Data/Tests/DataTests/ProcesadorDeFotoTests.swift.
 * Sin espacios en los nombres: el dex de minSdk 29 no los admite en pruebas instrumentadas.
 */
@RunWith(AndroidJUnit4::class)
class ProcesadorDeFotoTest {
    private val procesador = ProcesadorDeFotoAndroid()
    private val fotos = listOf("foto-con-gps.jpg", "foto-con-gps.heic", "foto-vertical.png")

    private fun recurso(nombre: String): ByteArray =
        InstrumentationRegistry.getInstrumentation().context.assets.open(nombre).use { it.readBytes() }

    /** `true` si los metadatos traen latitud y longitud (API de ExifInterface del framework, disponible en API 29). */
    @Suppress("DEPRECATION")
    private fun tieneLatLong(exif: ExifInterface) = exif.getLatLong(FloatArray(2))

    private fun esVerde(color: Int) = Color.green(color) > 180 && Color.red(color) < 80 && Color.blue(color) < 80

    private fun sinMetadatos(bytes: ByteArray, nombre: String) {
        val exif = ExifInterface(ByteArrayInputStream(bytes))
        assertFalse("$nombre sin GPS", tieneLatLong(exif))
        assertNull("$nombre sin GPS", exif.getAttribute(ExifInterface.TAG_GPS_LATITUDE))
        assertNull("$nombre sin EXIF", exif.getAttribute(ExifInterface.TAG_USER_COMMENT))
        assertNull("$nombre sin TIFF", exif.getAttribute(ExifInterface.TAG_MAKE))
        // Ni un segmento APP1 «Exif» en los bytes.
        val marca = "Exif".toByteArray(Charsets.US_ASCII) + byteArrayOf(0, 0)
        val tieneExif = (0..bytes.size - marca.size).any { i -> marca.indices.all { bytes[i + it] == marca[it] } }
        assertFalse("$nombre sin segmento Exif", tieneExif)
    }

    @Test fun cp172d_lasFotosDePruebaSiTraenGps() {
        for (nombre in listOf("foto-con-gps.jpg", "foto-con-gps.heic")) {
            assertTrue(nombre, tieneLatLong(ExifInterface(ByteArrayInputStream(recurso(nombre)))))
        }
    }

    @Test fun cp172c_laProcesadaEsUnJpegCuadradoDe512() {
        for (nombre in fotos) {
            val salida = procesador.procesar(FotoOriginal(recurso(nombre))).bytesJpeg
            assertEquals(nombre, FormatoDeFoto.JPEG, FormatoDeFoto.detectar(salida))
            val imagen = BitmapFactory.decodeByteArray(salida, 0, salida.size)
            assertEquals(nombre, 512, imagen.width)
            assertEquals(nombre, 512, imagen.height)
        }
    }

    @Test fun cp172d_laProcesadaNoTieneExifNiGps() {
        for (nombre in fotos) sinMetadatos(procesador.procesar(FotoOriginal(recurso(nombre))).bytesJpeg, nombre)
    }

    @Test fun cp172e_unJpegOriginalTambienSeRecodifica() {
        val original = recurso("foto-con-gps.jpg")

        val salida = procesador.procesar(FotoOriginal(original)).bytesJpeg

        assertFalse("no devuelve los bytes originales", salida.contentEquals(original))
        val imagen = BitmapFactory.decodeByteArray(salida, 0, salida.size)
        assertEquals(listOf(512, 512), listOf(imagen.width, imagen.height))
        sinMetadatos(salida, "foto-con-gps.jpg")
    }

    @Test fun cp172f_elRecorteEsElCuadradoCentral() {
        for (nombre in fotos) {
            val salida = procesador.procesar(FotoOriginal(recurso(nombre))).bytesJpeg
            val imagen = BitmapFactory.decodeByteArray(salida, 0, salida.size)
            // Las bandas roja y azul quedan fuera del cuadrado central: los bordes y el centro son verdes.
            for ((x, y) in listOf(256 to 256, 4 to 256, 507 to 256, 256 to 4, 256 to 507, 4 to 4, 507 to 507)) {
                val color = imagen.getPixel(x, y)
                assertTrue("$nombre ($x, $y) = ${Integer.toHexString(color)}", esVerde(color))
            }
        }
    }

    @Test fun cp172_unArchivoQueNoEsImagenEsFotoNoProcesable() {
        assertThrows(ErrorDePerfil.FotoNoProcesable::class.java) {
            procesador.procesar(FotoOriginal(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0x00, 0x01)))
        }
        assertThrows(ErrorDePerfil.FotoNoProcesable::class.java) { procesador.procesar(FotoOriginal(ByteArray(0))) }
    }
}
