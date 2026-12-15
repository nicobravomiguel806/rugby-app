import SwiftUI
import Domain

/// C-05 · «Tu fecha de nacimiento» (gate de D-1, §3.8): no se puede saltar; la única salida es «Cerrar sesión».
/// Espejo en Android: presentation/.../cuentas/FechaDeNacimientoScreen.kt.
public struct FechaDeNacimientoView: View {
    private let viewModel: FechaDeNacimientoViewModel
    private let cerrarSesion: () -> Void

    public init(viewModel: FechaDeNacimientoViewModel, cerrarSesion: @escaping () -> Void) {
        self.viewModel = viewModel
        self.cerrarSesion = cerrarSesion
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(TextosDeTutela.porQueLaFecha).accessibilityIdentifier("fecha.porQue")
                CampoDeFechaDeNacimiento(fecha: viewModel.fecha, propuesta: viewModel.fechaPropuesta, error: errorDeLaFecha,
                                         elegir: { viewModel.elegir(anio: $0, mes: $1, dia: $2) })
                if viewModel.esMenorDe13 {
                    Text(TextosDePerfil.menorDe13).foregroundStyle(.red).accessibilityIdentifier("fecha.menorDe13")
                }
                if case let .error(error) = viewModel.estado {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error == .sinConexion ? TextosDeTutela.sinConexionAlGuardarLaFecha : TextosDePerfil.mensaje(de: error))
                            .foregroundStyle(.red).accessibilityIdentifier("fecha.errorDeGuardado")
                        Button { Task { await viewModel.reintentar() } } label: {
                            Text("Reintentar").frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("fecha.reintentar")
                    }
                }
                Button { Task { await viewModel.guardar() } } label: {
                    Group { if viewModel.estado == .guardando { ProgressView() } else { Text("Guardar") } }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.estado == .guardando)
                .accessibilityIdentifier("fecha.guardar")
            }
            .padding()
        }
        .navigationTitle("Tu fecha de nacimiento")
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cerrar sesión", action: cerrarSesion).accessibilityIdentifier("fecha.cerrarSesion")
            }
        }
    }

    private var errorDeLaFecha: String? {
        if case let .editando(error?) = viewModel.estado, error != .menorDe13 { return TextosDePerfil.mensaje(de: error) }
        return nil
    }
}
