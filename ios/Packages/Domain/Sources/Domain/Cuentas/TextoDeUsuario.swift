// C-03 · Recorte y conteo de texto compartidos por los validadores (registro y perfil). Se cuentan puntos de código
// Unicode para dar lo mismo en Swift y en Kotlin. Espejo en Android: domain/.../cuentas/TextoDeUsuario.kt.

enum TextoDeUsuario {
    /// Sin espacios al inicio y al final.
    static func recortar(_ texto: String) -> String {
        let escalares = texto.unicodeScalars
        guard let inicio = escalares.firstIndex(where: { !$0.properties.isWhitespace }),
              let fin = escalares.lastIndex(where: { !$0.properties.isWhitespace }) else { return "" }
        return String(escalares[inicio...fin])
    }

    static func puntosDeCodigo(_ texto: String) -> Int {
        texto.unicodeScalars.count
    }
}
