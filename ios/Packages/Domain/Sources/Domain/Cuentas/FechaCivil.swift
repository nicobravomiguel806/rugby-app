// C-05 · Fecha civil (año, mes y día) sin zona horaria ni hora: la fecha de nacimiento y el «hoy» de la Ciudad de
// México (domain-model.md §1, «Edad y fecha de nacimiento»). Pura: sin Foundation. La zona horaria solo entra en Data
// (`RelojCivilDelSistema`). Espejo en Android: domain/.../cuentas/FechaCivil.kt.

public struct FechaCivil: Equatable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let anio: Int
    public let mes: Int
    public let dia: Int

    public init(anio: Int, mes: Int, dia: Int) {
        self.anio = anio
        self.mes = mes
        self.dia = dia
    }

    public static func < (a: FechaCivil, b: FechaCivil) -> Bool {
        (a.anio, a.mes, a.dia) < (b.anio, b.mes, b.dia)
    }

    /// Calendario gregoriano.
    public static func esBisiesto(_ anio: Int) -> Bool {
        (anio % 4 == 0 && anio % 100 != 0) || anio % 400 == 0
    }

    public static func diasDelMes(_ mes: Int, anio: Int) -> Int {
        switch mes {
        case 2: return esBisiesto(anio) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// El día existe en el calendario (sin 30 de febrero ni mes 13).
    public var esValida: Bool {
        (1...12).contains(mes) && dia >= 1 && dia <= Self.diasDelMes(mes, anio: anio)
    }

    /// «AAAA-MM-DD», el formato de `date` en PostgreSQL.
    public var description: String {
        "\(Self.rellenar(anio, 4))-\(Self.rellenar(mes, 2))-\(Self.rellenar(dia, 2))"
    }

    /// Lee «AAAA-MM-DD» (lo que devuelve el servidor). `nil` si no tiene ese formato o el día no existe.
    public static func desdeISO(_ texto: String) -> FechaCivil? {
        let partes = texto.split(separator: "-", omittingEmptySubsequences: false)
        guard partes.count == 3, partes[0].count == 4, partes[1].count == 2, partes[2].count == 2,
              let anio = Int(partes[0]), let mes = Int(partes[1]), let dia = Int(partes[2]) else { return nil }
        let fecha = FechaCivil(anio: anio, mes: mes, dia: dia)
        return fecha.esValida ? fecha : nil
    }

    private static func rellenar(_ numero: Int, _ ancho: Int) -> String {
        let texto = String(numero)
        return String(repeating: "0", count: max(0, ancho - texto.count)) + texto
    }
}
