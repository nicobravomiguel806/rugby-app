package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Formatos de foto admitidos (CA-5): JPEG, PNG y HEIC. Cualquier otro (GIF, WebP…) no se admite.
 * `detectar` reconoce el formato por los primeros bytes del archivo, no por la extensión ni por lo que diga el selector.
 * Espejo en iOS: Domain/Cuentas/FormatoDeFoto.swift.
 */
enum class FormatoDeFoto(val valorCrudo: String) {
    JPEG("jpeg"),
    PNG("png"),
    HEIC("heic"),
    ;

    companion object {
        /** Marcas `ftyp` de un HEIF/HEIC (la que pone el iPhone es `heic`). */
        internal val marcasHeic = setOf("heic", "heix", "heim", "heis", "hevc", "hevx", "mif1", "msf1")

        private val firmaJpeg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte())
        private val firmaPng = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A)

        /** El formato admitido de estos bytes, o `null` si no es JPEG, PNG ni HEIC. */
        fun detectar(bytes: ByteArray): FormatoDeFoto? {
            if (empiezaCon(bytes, firmaJpeg)) return JPEG
            if (empiezaCon(bytes, firmaPng)) return PNG
            if (bytes.size >= 12 && String(bytes, 4, 4, Charsets.US_ASCII) == "ftyp") {
                if (String(bytes, 8, 4, Charsets.US_ASCII) in marcasHeic) return HEIC
            }
            return null
        }

        private fun empiezaCon(bytes: ByteArray, firma: ByteArray) =
            bytes.size >= firma.size && firma.indices.all { bytes[it] == firma[it] }
    }
}
