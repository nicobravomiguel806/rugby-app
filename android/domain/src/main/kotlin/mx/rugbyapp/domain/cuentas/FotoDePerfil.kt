package mx.rugbyapp.domain.cuentas

/**
 * C-03 · La foto que elige la persona (`FotoOriginal`) y la que se sube (`FotoProcesada`: JPEG cuadrado de 512 px sin
 * metadatos, ADR 0012). `toString()` nunca imprime los bytes. Espejo en iOS: Domain/Cuentas/FotoDePerfil.swift.
 *
 * @property formato `null` si el archivo no es de un formato admitido (GIF, WebP…): el validador da `FormatoNoAdmitido`.
 */
class FotoOriginal(val bytes: ByteArray, val formato: FormatoDeFoto?) {
    /** Detecta el formato por los primeros bytes. */
    constructor(bytes: ByteArray) : this(bytes, FormatoDeFoto.detectar(bytes))

    override fun equals(other: Any?) = other is FotoOriginal && other.formato == formato && other.bytes.contentEquals(bytes)
    override fun hashCode() = 31 * bytes.contentHashCode() + (formato?.hashCode() ?: 0)
    override fun toString() = "FotoOriginal(formato: ${formato?.valorCrudo ?: "no admitido"}, bytes: ${bytes.size})"
}

class FotoProcesada(val bytesJpeg: ByteArray) {
    override fun equals(other: Any?) = other is FotoProcesada && other.bytesJpeg.contentEquals(bytesJpeg)
    override fun hashCode() = bytesJpeg.contentHashCode()
    override fun toString() = "FotoProcesada(bytes: ${bytesJpeg.size})"
}
