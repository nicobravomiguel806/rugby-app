package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Recorte y conteo de texto compartidos por los validadores (registro y perfil). Se cuentan puntos de código
 * Unicode para dar lo mismo en Swift y en Kotlin. Espejo en iOS: Domain/Cuentas/TextoDeUsuario.swift.
 */
internal object TextoDeUsuario {
    /** Sin espacios al inicio y al final. */
    fun recortar(texto: String): String = texto.trim { it.isWhitespace() }

    fun puntosDeCodigo(texto: String): Int = texto.codePointCount(0, texto.length)
}
