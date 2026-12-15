import PhotosUI
import SwiftUI
import UIKit
import Domain

/// C-03 · «Crea tu perfil» (§3.8): foto con «Obligatoria» u «Opcional» según los tipos, Nombre y Apellidos (precargados con
/// Google), «Guardar perfil» y, si falla, el mensaje de CA-8 con «Reintentar». El selector de fotos del sistema no pide
/// permiso de galería. Espejo en Android: presentation/.../cuentas/CrearPerfilScreen.kt.
/// C-05 · Suma «Fecha de nacimiento» (obligatoria) antes de «Guardar perfil»; con menos de 13 el mensaje de C-10 y
/// «Cerrar sesión» (P-7); con 13 a 17 y Médico, «Solo para mayores de 18» y «Quitar Médico» (D-13).
public struct CrearPerfilView: View {
    @Bindable private var viewModel: CrearPerfilViewModel
    @State private var seleccion: PhotosPickerItem?
    private let cerrarSesion: () -> Void

    public init(viewModel: CrearPerfilViewModel, cerrarSesion: @escaping () -> Void = {}) {
        self.viewModel = viewModel
        self.cerrarSesion = cerrarSesion
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                foto
                CampoConMarco(titulo: "Nombre", error: error(.nombreInvalido)) {
                    TextField("Nombre", text: $viewModel.nombre)
                        .textContentType(.givenName)
                        .accessibilityIdentifier("perfil.nombre")
                }
                CampoConMarco(titulo: "Apellidos", error: error(.apellidosInvalidos)) {
                    TextField("Apellidos", text: $viewModel.apellidos)
                        .textContentType(.familyName)
                        .accessibilityIdentifier("perfil.apellidos")
                }
                if let sinTipos = error(.sinTipos) {
                    Text(sinTipos).foregroundStyle(.red)
                }
                CampoDeFechaDeNacimiento(
                    fecha: viewModel.fechaDeNacimiento,
                    propuesta: viewModel.fechaPropuesta,
                    error: [ErrorDePerfil.fechaObligatoria, .fechaFutura, .fechaFueraDeRango].compactMap(error).first,
                    elegir: { viewModel.elegirFecha(anio: $0, mes: $1, dia: $2) }
                )
                if viewModel.esMenorDe13 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(TextosDePerfil.menorDe13).foregroundStyle(.red).accessibilityIdentifier("perfil.menorDe13")
                        Button("Cerrar sesión", action: cerrarSesion).frame(minHeight: 44)
                            .accessibilityIdentifier("perfil.menorDe13.cerrarSesion")
                    }
                }
                if viewModel.tipos.contains(.medico), !viewModel.medicoPermitido || error(.medicoMenorDeEdad) != nil {
                    HStack {
                        Text("Médico · Solo para mayores de 18").foregroundStyle(.red).accessibilityIdentifier("perfil.medico.soloAdultos")
                        Spacer()
                        Button("Quitar Médico") { viewModel.quitarMedico() }.frame(minHeight: 44)
                            .accessibilityIdentifier("perfil.medico.quitar")
                    }
                }
                if case let .error(error) = viewModel.estado {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(TextosDePerfil.mensaje(de: error)).foregroundStyle(.red).accessibilityIdentifier("perfil.error")
                        Button { Task { await viewModel.reintentar() } } label: {
                            Text("Reintentar").frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("perfil.reintentar")
                    }
                }
                Button { Task { await viewModel.guardar() } } label: {
                    Group { if viewModel.estado == .guardando { ProgressView() } else { Text("Guardar perfil") } }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.estado == .guardando)
                .accessibilityIdentifier("perfil.guardar")
            }
            .padding()
        }
        .navigationTitle("Crea tu perfil")
        .task { await viewModel.cargarFotoDePrecarga() }
        .onChange(of: seleccion) { _, item in
            guard let item else { return }
            Task {
                if let datos = try? await item.loadTransferable(type: Data.self) { viewModel.elegirFoto([UInt8](datos)) }
            }
        }
    }

    private var foto: some View {
        VStack(spacing: 8) {
            Group {
                if let bytes = viewModel.foto?.bytes, let imagen = UIImage(data: Data(bytes)) {
                    Image(uiImage: imagen).resizable().scaledToFill()
                } else {
                    Image(systemName: "person.crop.circle.fill").resizable().scaledToFit().foregroundStyle(.secondary)
                }
            }
            .frame(width: 112, height: 112)
            .clipShape(Circle())
            .accessibilityHidden(true)
            Text(viewModel.fotoEsObligatoria ? "Foto · Obligatoria" : "Foto · Opcional")
                .font(.subheadline.bold())
                .accessibilityIdentifier("perfil.foto.requisito")
            HStack {
                PhotosPicker(selection: $seleccion, matching: .images) {
                    Text(viewModel.foto == nil ? "Elegir foto" : "Cambiar foto").frame(minHeight: 44)
                }
                .accessibilityIdentifier("perfil.foto.elegir")
                if viewModel.foto != nil {
                    Button("Quitar", role: .destructive) { viewModel.quitarFoto(); seleccion = nil }.frame(minHeight: 44)
                }
            }
            Text("Se recorta en un cuadrado y se le quitan los datos de ubicación antes de subirla.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            ForEach([ErrorDePerfil.fotoObligatoria, .fotoDemasiadoGrande, .formatoNoAdmitido], id: \.self) { tipo in
                if let texto = error(tipo) {
                    Text(texto).font(.footnote).foregroundStyle(.red).accessibilityIdentifier("perfil.foto.error")
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func error(_ tipo: ErrorDePerfil) -> String? {
        viewModel.errores.contains(tipo) ? TextosDePerfil.mensaje(de: tipo) : nil
    }
}

/// C-03 · P-2: al arrancar sin red y sin la marca de perfil confirmado. «Reintentar» vuelve a preguntar al servidor.
public struct PerfilSinConexionView: View {
    private let reintentar: () -> Void
    private let cerrarSesion: () -> Void

    public init(reintentar: @escaping () -> Void, cerrarSesion: @escaping () -> Void) {
        self.reintentar = reintentar
        self.cerrarSesion = cerrarSesion
    }

    public var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.slash").font(.system(size: 48)).accessibilityHidden(true)
            Text(TextosDePerfil.sinConexionAlArrancar)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("perfil.sinConexion")
            Button(action: reintentar) { Text("Reintentar").frame(maxWidth: .infinity, minHeight: 44) }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("perfil.sinConexion.reintentar")
        }
        .padding()
        .navigationTitle("Crea tu perfil")
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cerrar sesión", action: cerrarSesion).accessibilityIdentifier("perfil.cerrarSesion")
            }
        }
    }
}
