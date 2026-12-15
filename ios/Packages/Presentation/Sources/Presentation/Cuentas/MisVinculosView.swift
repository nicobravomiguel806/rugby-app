import SwiftUI
import Domain

/// C-05 · «Mis vínculos» (§3.8): la lista del servidor con su estado, «Tengo un código» y «Generar código».
/// Espejo en Android: presentation/.../cuentas/MisVinculosScreen.kt.
public struct MisVinculosView: View {
    private let viewModel: MisVinculosViewModel
    private let tengoUnCodigo: () -> Void
    private let generarCodigo: () -> Void
    private let abrir: (Vinculo) -> Void

    public init(viewModel: MisVinculosViewModel, tengoUnCodigo: @escaping () -> Void, generarCodigo: @escaping () -> Void,
                abrir: @escaping (Vinculo) -> Void) {
        self.viewModel = viewModel
        self.tengoUnCodigo = tengoUnCodigo
        self.generarCodigo = generarCodigo
        self.abrir = abrir
    }

    public var body: some View {
        List {
            if let aviso = viewModel.avisoDelMenor {
                Text(aviso).accessibilityIdentifier("vinculos.avisoDelMenor")
            }
            Section {
                switch viewModel.estado {
                case .cargando:
                    ProgressView()
                case let .error(error):
                    Text(TextosDeTutela.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("vinculos.error")
                    Button("Reintentar") { Task { await viewModel.cargar() } }.frame(minHeight: 44)
                case .listo:
                    if viewModel.vinculos.isEmpty {
                        Text("Todavía no tienes vínculos").foregroundStyle(.secondary)
                    }
                    ForEach(viewModel.vinculos, id: \.otraPersonaId) { vinculo in
                        if viewModel.sePuedeAbrir(vinculo) {
                            Button(viewModel.descripcion(de: vinculo)) { abrir(vinculo) }.frame(minHeight: 44)
                                .accessibilityIdentifier("vinculos.fila")
                        } else {
                            Text(viewModel.descripcion(de: vinculo)).frame(minHeight: 44).accessibilityIdentifier("vinculos.fila")
                        }
                    }
                }
            }
            Section {
                Button("Tengo un código", action: tengoUnCodigo).frame(minHeight: 44).accessibilityIdentifier("vinculos.tengoCodigo")
                Button("Generar código", action: generarCodigo).frame(minHeight: 44).accessibilityIdentifier("vinculos.generar")
            }
        }
        .navigationTitle(viewModel.titulo)
        .task { await viewModel.cargar() }
    }
}
