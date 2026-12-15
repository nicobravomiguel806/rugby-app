// C-05 · La fecha de nacimiento que se captura (D-1, D-3, P-7; domain-model.md §1): obligatoria, no futura, desde el
// 1 de enero de 1900 y con 13 años o más. Pura: sin Foundation. Espejo en Android: domain/.../cuentas/ValidadorDeFechaDeNacimiento.kt.

public struct ValidadorDeFechaDeNacimiento: Sendable {
    public static let fechaMinima = FechaCivil(anio: 1900, mes: 1, dia: 1)

    private let calculadora: CalculadoraDeEdad

    public init(calculadora: CalculadoraDeEdad = CalculadoraDeEdad()) {
        self.calculadora = calculadora
    }

    /// El primer error, en orden: obligatoria, fuera de rango (o día inexistente), futura, menor de 13. `nil` si es válida.
    public func validar(_ fecha: FechaCivil?, hoy: FechaCivil) -> ErrorDePerfil? {
        guard let fecha else { return .fechaObligatoria }
        if !fecha.esValida || fecha < Self.fechaMinima { return .fechaFueraDeRango }
        if fecha > hoy { return .fechaFutura }
        if calculadora.etapa(nacimiento: fecha, hoy: hoy) == .menorDe13 { return .menorDe13 }
        return nil
    }
}
