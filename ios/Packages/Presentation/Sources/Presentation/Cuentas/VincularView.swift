import SwiftUI
import Domain

/// C-05 · «Vincular» (§3.8): el campo de 6 caracteres y «Vincular». Si falla, el mensaje y «Reintentar» con el mismo código.
/// Espejo en Android: presentation/.../cuentas/VincularScreen.kt.
public struct VincularView: View {
    @Bindable private var viewModel: VincularViewModel

    public init(viewModel: VincularViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            TextField("Código de 6 caracteres", text: $viewModel.codigo)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .font(.title2.monospaced())
                .frame(minHeight: 44)
                .accessibilityIdentifier("vincular.codigo")
            if case let .error(error) = viewModel.estado {
                Text(TextosDeTutela.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("vincular.error")
            }
            Button { Task { await viewModel.enviar() } } label: {
                Group {
                    if viewModel.estado == .vinculando { ProgressView() } else {
                        Text(isError ? "Reintentar" : "Vincular")
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.estado == .vinculando)
            .accessibilityIdentifier("vincular.enviar")
            Spacer()
        }
        .padding()
        .navigationTitle("Vincular")
    }

    private var isError: Bool {
        if case .error = viewModel.estado { return true }
        return false
    }
}
