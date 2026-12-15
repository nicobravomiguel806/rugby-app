import SwiftUI
import UIKit
import Domain

/// C-03 · «Mi perfil» simplificado (P-6): foto, nombre y chips de tipos; sin liga, sin «Siguientes pasos» y sin barra de
/// pestañas. «Continuar» lleva a Inicio. Espejo en Android: presentation/.../cuentas/MiPerfilScreen.kt.
public struct MiPerfilView: View {
    private let viewModel: MiPerfilViewModel
    private let continuar: () -> Void

    public init(viewModel: MiPerfilViewModel, continuar: @escaping () -> Void) {
        self.viewModel = viewModel
        self.continuar = continuar
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Group {
                    if let bytes = viewModel.foto, let imagen = UIImage(data: Data(bytes)) {
                        Image(uiImage: imagen).resizable().scaledToFill()
                    } else {
                        Image(systemName: "person.crop.circle.fill").resizable().scaledToFit().foregroundStyle(.secondary)
                    }
                }
                .frame(width: 120, height: 120)
                .clipShape(Circle())
                .accessibilityHidden(true)
                Text(viewModel.nombreCompleto)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("miPerfil.nombre")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(viewModel.tipos, id: \.self) { tipo in
                        Text(TextosDePerfil.nombre(de: tipo))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                            .accessibilityIdentifier("miPerfil.tipo.\(tipo.rawValue)")
                    }
                }
                Button(action: continuar) { Text("Continuar").frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("miPerfil.continuar")
            }
            .padding()
        }
        .navigationTitle("Mi perfil")
        .navigationBarBackButtonHidden(true)
        .task { await viewModel.cargarFoto() }
    }
}
