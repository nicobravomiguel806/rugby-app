package mx.rugbyapp.data.cuentas

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * C-03 · CP-172d (parte JVM): quitar los segmentos de metadatos del JPEG de salida. El procesado completo con fotos
 * reales es instrumentado (app/src/androidTest/.../ProcesadorDeFotoTest.kt). Mismo caso que
 * ios/Packages/Data/Tests/DataTests/ProcesadorDeFotoTests.swift (test_CP172d_quitarSegmentosDeMetadatos…).
 */
class ProcesadorDeFotoAndroidTest {
    private fun bytes(vararg valores: Int) = ByteArray(valores.size) { valores[it].toByte() }

    @Test fun `CP-172d quitar segmentos de metadatos deja solo JFIF y la imagen`() {
        val jpeg = bytes(
            0xFF, 0xD8,
            0xFF, 0xE0, 0x00, 0x04, 0x4A, 0x46, // APP0 (JFIF): se queda
            0xFF, 0xE1, 0x00, 0x04, 0x45, 0x78, // APP1 (EXIF): se va
            0xFF, 0xE2, 0x00, 0x03, 0x49, // APP2 (ICC): se va
            0xFF, 0xFE, 0x00, 0x03, 0x43, // COM: se va
            0xFF, 0xDB, 0x00, 0x03, 0x01, // DQT: se queda
            0xFF, 0xDA, 0x00, 0x02, 0x11, 0x22, 0xFF, 0xD9,
        )
        assertArrayEquals(
            bytes(0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x04, 0x4A, 0x46, 0xFF, 0xDB, 0x00, 0x03, 0x01, 0xFF, 0xDA, 0x00, 0x02, 0x11, 0x22, 0xFF, 0xD9),
            ProcesadorDeFotoAndroid.quitarSegmentosDeMetadatos(jpeg),
        )
        assertNull(ProcesadorDeFotoAndroid.quitarSegmentosDeMetadatos(bytes(0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x40, 0x00, 0x00)))
    }
}
