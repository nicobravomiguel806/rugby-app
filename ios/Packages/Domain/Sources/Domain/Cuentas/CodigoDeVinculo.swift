// C-05 · Código de vínculo entre tutor y menor (D-4, P-11; domain-model.md §1, «Tutela»): 6 caracteres de un alfabeto
// de 32 símbolos, sin 0, 1, I ni O. Lo genera el servidor; aquí solo se normaliza lo que escribe la persona y se revisa
// el formato antes de la red, para no gastar intentos (CP-224a). Pura: sin Foundation.
// Espejo en Android: domain/.../cuentas/CodigoDeVinculo.kt.

public struct CodigoDeVinculo: Equatable, Hashable, Sendable {
    public static let alfabeto = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    public static let longitud = 6

    public let valor: String

    private init(valor: String) {
        self.valor = valor
    }

    /// Quita espacios y guiones, pasa a mayúsculas y exige 6 caracteres del alfabeto. Si no, `ErrorDeTutela.formatoInvalido`.
    public static func desde(_ texto: String) throws -> CodigoDeVinculo {
        let limpio = String(String.UnicodeScalarView(texto.unicodeScalars.filter { !$0.properties.isWhitespace && $0 != "-" }))
            .uppercased()
        guard limpio.unicodeScalars.count == longitud,
              limpio.unicodeScalars.allSatisfy({ alfabeto.unicodeScalars.contains($0) }) else {
            throw ErrorDeTutela.formatoInvalido
        }
        return CodigoDeVinculo(valor: limpio)
    }
}
