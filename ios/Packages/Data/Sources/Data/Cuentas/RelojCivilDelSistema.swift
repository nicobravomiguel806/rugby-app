// C-05 · El «hoy» civil de la Ciudad de México (P-6): la misma fecha que usa el servidor (`privado.hoy_en_mexico()`),
// sin importar la zona horaria del teléfono. Espejo en Android: data/.../cuentas/RelojCivilDelSistema.kt.
import Foundation
import Domain

public struct RelojCivilDelSistema: RelojCivil {
    static let zona = TimeZone(identifier: "America/Mexico_City")!

    private let ahora: @Sendable () -> Date

    public init() {
        self.init(ahora: { Date() })
    }

    init(ahora: @escaping @Sendable () -> Date) {
        self.ahora = ahora
    }

    public func hoyEnMexico() -> FechaCivil {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = Self.zona
        let partes = calendario.dateComponents([.year, .month, .day], from: ahora())
        return FechaCivil(anio: partes.year ?? 1970, mes: partes.month ?? 1, dia: partes.day ?? 1)
    }
}
