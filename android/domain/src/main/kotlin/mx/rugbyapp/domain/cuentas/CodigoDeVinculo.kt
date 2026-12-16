package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Código de vínculo entre tutor y menor (D-4, P-11; domain-model.md §1, «Tutela»): 6 caracteres de un alfabeto
 * de 32 símbolos, sin 0, 1, I ni O. Lo genera el servidor; aquí solo se normaliza lo que escribe la persona y se revisa
 * el formato antes de la red, para no gastar intentos (CP-224a). Espejo en iOS: Domain/Cuentas/CodigoDeVinculo.swift.
 */
class CodigoDeVinculo private constructor(val valor: String) {
    override fun equals(other: Any?) = other is CodigoDeVinculo && other.valor == valor
    override fun hashCode() = valor.hashCode()
    override fun toString() = "CodigoDeVinculo($valor)"

    companion object {
        const val ALFABETO = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
        const val LONGITUD = 6

        /** Quita espacios y guiones, pasa a mayúsculas y exige 6 caracteres del alfabeto. Si no, `ErrorDeTutela.FormatoInvalido`. */
        fun desde(texto: String): CodigoDeVinculo {
            val sinSeparadores = StringBuilder()
            var i = 0
            while (i < texto.length) {
                val punto = texto.codePointAt(i)
                if (!Character.isWhitespace(punto) && !Character.isSpaceChar(punto) && punto != '-'.code) sinSeparadores.appendCodePoint(punto)
                i += Character.charCount(punto)
            }
            val limpio = sinSeparadores.toString().uppercase()
            if (limpio.codePointCount(0, limpio.length) != LONGITUD || limpio.any { it !in ALFABETO }) {
                throw ErrorDeTutela.FormatoInvalido
            }
            return CodigoDeVinculo(limpio)
        }
    }
}
