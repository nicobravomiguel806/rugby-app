import SwiftUI
import Domain

/// C-03 · «¿Cómo participas?» (§3.8, P-6; Figma pendiente de actualizar). Fan marcado; Médico sin candado (CA-3).
/// Sin perfil no se entra a la app (CA-7): no hay «Atrás»; la única salida es «Cerrar sesión».
/// Espejo en Android: presentation/.../cuentas/TiposDePerfilScreen.kt.
public struct TiposDePerfilView: View {
    private let viewModel: TiposDePerfilViewModel
    private let continuar: () -> Void
    private let cerrarSesion: () -> Void

    public init(viewModel: TiposDePerfilViewModel, continuar: @escaping () -> Void, cerrarSesion: @escaping () -> Void) {
        self.viewModel = viewModel
        self.continuar = continuar
        self.cerrarSesion = cerrarSesion
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Elige uno o varios. Puedes cambiar Fan por otro tipo.")
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(viewModel.opciones, id: \.self) { tipo in
                        ChipDeTipo(tipo: tipo, marcado: viewModel.tipos.contains(tipo)) { viewModel.alternar(tipo) }
                    }
                }
                Text("Los tipos no dan permisos: los permisos llegan cuando un equipo o un administrador te valida.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let error = viewModel.error {
                    Text(TextosDePerfil.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("tipos.error")
                }
                Button {
                    if viewModel.continuar() { continuar() }
                } label: {
                    Text("Continuar").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("tipos.continuar")
            }
            .padding()
        }
        .navigationTitle("¿Cómo participas?")
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cerrar sesión", action: cerrarSesion).accessibilityIdentifier("perfil.cerrarSesion")
            }
        }
    }
}

struct ChipDeTipo: View {
    let tipo: TipoDePerfil
    let marcado: Bool
    let alternar: () -> Void

    var body: some View {
        Button(action: alternar) {
            HStack {
                Image(systemName: marcado ? "checkmark.circle.fill" : "circle").accessibilityHidden(true)
                Text(TextosDePerfil.nombre(de: tipo))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(marcado ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.08), in: Capsule())
            .overlay(Capsule().stroke(marcado ? Color.accentColor : Color.secondary.opacity(0.4)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tipos.\(tipo.rawValue)")
        .accessibilityAddTraits(marcado ? .isSelected : [])
    }
}
