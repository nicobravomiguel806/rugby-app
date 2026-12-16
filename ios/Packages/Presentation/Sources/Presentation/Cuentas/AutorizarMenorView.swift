import SwiftUI
import Domain

/// C-05 · «Autoriza a <nombre>» (D-11, §3.8): el aviso vigente (reutiliza el enlace de `ComponentesDelAviso`) y
/// «Acepto en nombre de <nombre>». Espejo en Android: presentation/.../cuentas/AutorizarMenorScreen.kt.
public struct AutorizarMenorView: View {
    private let viewModel: AutorizarMenorViewModel
    private let urlDelAviso: URL?
    @State private var leido = false

    public init(viewModel: AutorizarMenorViewModel, urlDelAviso: URL?) {
        self.viewModel = viewModel
        self.urlDelAviso = urlDelAviso
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Como su mamá, papá o tutor, aceptas el Aviso de Privacidad en nombre de \(viewModel.menor.nombre). Así podrá unirse a un equipo y registrar sus datos.")
                CasillaDelAviso(acepto: $leido, urlDelAviso: urlDelAviso)
                if case let .error(error) = viewModel.estado {
                    Text(TextosDeTutela.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("autorizar.error")
                }
                Button { Task { await viewModel.aceptar() } } label: {
                    Group { if viewModel.estado == .autorizando { ProgressView() } else { Text(viewModel.boton) } }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!leido || viewModel.estado == .autorizando)
                .accessibilityIdentifier("autorizar.aceptar")
            }
            .padding()
        }
        .navigationTitle(viewModel.titulo)
    }
}
