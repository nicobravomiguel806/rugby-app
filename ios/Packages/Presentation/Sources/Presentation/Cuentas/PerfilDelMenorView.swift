import SwiftUI
import UIKit
import Domain

/// C-05 · «Perfil del menor» (§3.8): nombre, «15 años», estado, la foto y «Aprobar foto» (P-4, H-1) y «Corregir fecha de nacimiento»
/// (D-10, P-8: si con la fecha nueva cumple 18, se pide confirmar). Espejo en Android: presentation/.../cuentas/PerfilDelMenorScreen.kt.
public struct PerfilDelMenorView: View {
    private let viewModel: PerfilDelMenorViewModel
    @State private var corrigiendo = false
    @State private var fechaNueva: FechaCivil?
    @State private var confirmar = false

    public init(viewModel: PerfilDelMenorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(viewModel.nombreCompleto).font(.title2.bold()).accessibilityIdentifier("menor.nombre")
                if let edad = viewModel.edad { Text(edad).accessibilityIdentifier("menor.edad") }
                Text(viewModel.estado).accessibilityIdentifier("menor.estado")
                mensaje
                if viewModel.menor.estado != .terminado {
                    // H-1: el tutor ve la foto que aprueba.
                    if let foto = viewModel.foto, let imagen = UIImage(data: Data(foto.bytes)) {
                        Image(uiImage: imagen).resizable().scaledToFill().frame(width: 120, height: 120).clipShape(Circle())
                            .accessibilityLabel("Foto de \(viewModel.menor.nombre)").accessibilityIdentifier("menor.foto")
                    } else {
                        Text("Sin foto para aprobar").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("menor.sinFoto")
                    }
                    Button("Aprobar foto") { Task { await viewModel.aprobarLaFoto() } }
                        .frame(minHeight: 44).accessibilityIdentifier("menor.aprobarFoto")
                        .disabled(!viewModel.puedeAprobarFoto)
                    Button("Corregir fecha de nacimiento") { corrigiendo = true }
                        .frame(minHeight: 44).accessibilityIdentifier("menor.corregirFecha")
                    if corrigiendo {
                        CampoDeFechaDeNacimiento(fecha: fechaNueva, propuesta: viewModel.fechaPropuesta, error: nil, elegir: { fechaNueva = FechaCivil(anio: $0, mes: $1, dia: $2) })
                        Button("Guardar fecha") {
                            guard let fechaNueva else { return }
                            if viewModel.terminaLaTutela(con: fechaNueva) { confirmar = true } else { guardar(fechaNueva) }
                        }
                        .frame(minHeight: 44)
                        .disabled(fechaNueva == nil)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Perfil del menor")
        .task { await viewModel.cargarFoto() }
        .confirmationDialog("Con esta fecha ya es mayor de edad y dejarás de ser su tutor", isPresented: $confirmar, titleVisibility: .visible) {
            Button("Guardar fecha", role: .destructive) { if let fechaNueva { guardar(fechaNueva) } }
            Button("Cancelar", role: .cancel) {}
        }
    }

    @ViewBuilder private var mensaje: some View {
        switch viewModel.accion {
        case .fotoAprobada: Text("Foto aprobada").accessibilityIdentifier("menor.mensaje")
        case .fechaCorregida: Text("Fecha corregida").accessibilityIdentifier("menor.mensaje")
        case .tutelaTerminada: Text("\(viewModel.menor.nombre) ya es mayor de edad y administra su cuenta").accessibilityIdentifier("menor.mensaje")
        case let .error(error): Text(TextosDeTutela.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("menor.mensaje")
        case let .errorDeFecha(error): Text(TextosDePerfil.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("menor.mensaje")
        case .ninguna, .enCurso: EmptyView()
        }
    }

    private func guardar(_ fecha: FechaCivil) {
        corrigiendo = false
        Task { await viewModel.corregir(a: fecha) }
    }
}
