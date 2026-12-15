import SwiftUI
import Domain

/// R-1 · La fecha que propone «Usar esta fecha»: hoy − 18 años, con el «hoy» de la CDMX que da `RelojCivil` (nunca el
/// del dispositivo). Sin 29 de febrero ese año, el 28 (ya cumplió 18).
enum PropuestaDeFecha {
    static func desde(hoy: FechaCivil) -> FechaCivil {
        let anio = hoy.anio - 18
        return FechaCivil(anio: anio, mes: hoy.mes, dia: min(hoy.dia, FechaCivil.diasDelMes(hoy.mes, anio: anio)))
    }
}

/// C-05 · Selector de la fecha de nacimiento (D-1). Solo traduce la fecha que eligió la persona (día del calendario del
/// teléfono) a `FechaCivil`; la validación la hace Domain. `propuesta` la da el ViewModel desde el reloj de la CDMX (R-1).
/// Espejo en Android: presentation/.../cuentas/CampoDeFechaDeNacimiento.kt.
struct CampoDeFechaDeNacimiento: View {
    let fecha: FechaCivil?
    let propuesta: FechaCivil
    let error: String?
    let elegir: (Int, Int, Int) -> Void
    @State private var seleccion: Date

    init(fecha: FechaCivil?, propuesta: FechaCivil, error: String?, elegir: @escaping (Int, Int, Int) -> Void) {
        self.fecha = fecha
        self.propuesta = propuesta
        self.error = error
        self.elegir = elegir
        // Mediodía del día propuesto en el calendario del teléfono: el selector muestra ese mismo día.
        let dia = DateComponents(year: propuesta.anio, month: propuesta.mes, day: propuesta.dia, hour: 12)
        _seleccion = State(initialValue: Calendar(identifier: .gregorian).date(from: dia) ?? Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            DatePicker("Fecha de nacimiento", selection: $seleccion, in: ...Date(), displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "es_MX"))
                .frame(minHeight: 44)
                .accessibilityIdentifier("fecha.selector")
                .onChange(of: seleccion) { _, nueva in elegirDesde(nueva) }
            if fecha == nil {
                Button("Usar esta fecha") { elegir(propuesta.anio, propuesta.mes, propuesta.dia) }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("fecha.usar")
            } else if let fecha {
                Text("Elegiste \(fecha.description)").font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("fecha.elegida")
            }
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red).accessibilityIdentifier("fecha.error")
            }
        }
    }

    private func elegirDesde(_ fecha: Date) {
        let partes = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: fecha)
        guard let anio = partes.year, let mes = partes.month, let dia = partes.day else { return }
        elegir(anio, mes, dia)
    }
}
