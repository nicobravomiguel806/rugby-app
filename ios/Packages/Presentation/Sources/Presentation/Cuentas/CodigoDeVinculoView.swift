import SwiftUI
import Domain

/// C-05 · «Código de vínculo» (§3.8): el código grande, cuándo vence y a quién compartirlo.
/// Espejo en Android: presentation/.../cuentas/CodigoDeVinculoScreen.kt.
public struct CodigoDeVinculoView: View {
    private let viewModel: CodigoDeVinculoViewModel

    public init(viewModel: CodigoDeVinculoViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 16) {
            switch viewModel.estado {
            case .cargando:
                ProgressView()
            case .listo:
                Text(viewModel.codigo ?? "")
                    .font(.system(size: 44, weight: .bold, design: .monospaced))
                    .accessibilityIdentifier("codigo.valor")
                    .textSelection(.enabled)
                Text(viewModel.vence ?? "").accessibilityIdentifier("codigo.vence")
                Text(viewModel.aviso).font(.footnote).foregroundStyle(.secondary)
            case let .error(error):
                Text(TextosDeTutela.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("codigo.error")
                Button { Task { await viewModel.cargar() } } label: {
                    Text("Reintentar").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .navigationTitle("Código de vínculo")
        .task { await viewModel.cargar() }
    }
}
