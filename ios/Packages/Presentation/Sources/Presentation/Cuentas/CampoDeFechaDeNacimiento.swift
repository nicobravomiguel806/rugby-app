import SwiftUI
import Domain

/// C-05 · Selector de la fecha de nacimiento (D-1). Solo traduce la fecha que eligió la persona (día del calendario del
/// teléfono) a `FechaCivil`; la validación la hace Domain. Espejo en Android: presentation/.../cuentas/CampoDeFechaDeNacimiento.kt.
struct CampoDeFechaDeNacimiento: View {
    let fecha: FechaCivil?
    let error: String?
    let elegir: (Int, Int, Int) -> Void
    @State private var seleccion = Calendar(identifier: .gregorian).date(byAdding: .year, value: -18, to: Date()) ?? Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            DatePicker("Fecha de nacimiento", selection: $seleccion, in: ...Date(), displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "es_MX"))
                .frame(minHeight: 44)
                .accessibilityIdentifier("fecha.selector")
                .onChange(of: seleccion) { _, nueva in elegirDesde(nueva) }
            if fecha == nil {
                Button("Usar esta fecha") { elegirDesde(seleccion) }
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
