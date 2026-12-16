// C-05 · Edad y etapa de edad (D-2, D-3, D-9, P-6; domain-model.md §1, «Edad y fecha de nacimiento»). Se cumplen años
// el día del cumpleaños; quien nació un 29 de febrero los cumple el 1 de marzo en los años no bisiestos. Aritmética
// entera, sin `Calendar` (que daría el 28 de febrero): la misma regla que `privado.cumpleanos` en SQL y que
// CalculadoraDeEdad.kt (CP-220). Espejo en Android: domain/.../cuentas/CalculadoraDeEdad.kt.

public enum EtapaDeEdad: Equatable, Sendable {
    /// Menos de 13: sin cuenta propia (C-10).
    case menorDe13
    /// De 13 a 17.
    case menor
    /// 18 o más.
    case adulto
}

public struct CalculadoraDeEdad: Sendable {
    public static let edadMinimaDeCuenta = 13
    public static let mayoriaDeEdad = 18

    public init() {}

    /// El día en que se cumplen `anios` años.
    public func cumpleanos(_ nacimiento: FechaCivil, anios: Int) -> FechaCivil {
        let anio = nacimiento.anio + anios
        if nacimiento.mes == 2 && nacimiento.dia == 29 && !FechaCivil.esBisiesto(anio) {
            return FechaCivil(anio: anio, mes: 3, dia: 1)
        }
        return FechaCivil(anio: anio, mes: nacimiento.mes, dia: nacimiento.dia)
    }

    /// Años cumplidos en `hoy`.
    public func edad(nacimiento: FechaCivil, hoy: FechaCivil) -> Int {
        let anios = hoy.anio - nacimiento.anio
        return cumpleanos(nacimiento, anios: anios) > hoy ? anios - 1 : anios
    }

    /// `nil` si no hay fecha (edad desconocida).
    public func etapa(nacimiento: FechaCivil?, hoy: FechaCivil) -> EtapaDeEdad? {
        guard let nacimiento else { return nil }
        if cumpleanos(nacimiento, anios: Self.edadMinimaDeCuenta) > hoy { return .menorDe13 }
        if cumpleanos(nacimiento, anios: Self.mayoriaDeEdad) > hoy { return .menor }
        return .adulto
    }
}
