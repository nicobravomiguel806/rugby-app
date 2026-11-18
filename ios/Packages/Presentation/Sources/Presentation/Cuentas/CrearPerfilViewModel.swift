import Observation
import Domain

/// C-03 · Estado de «Crea tu perfil» (CA-4, CA-5, CA-8, CA-9). Espejo en Android: presentation/.../cuentas/CrearPerfilViewModel.kt.
public enum EstadoDeCrearPerfil: Equatable, Sendable {
    case editando(errores: [ErrorDePerfil])
    case guardando
    /// Creado o ya existente (otro dispositivo, CA-9): la App muestra «Mi perfil».
    case guardado(Perfil)
    /// CA-8: no quedó nada a medias; «Reintentar» repite con lo mismo que se llenó.
    case error(ErrorDePerfil)
}

/// C-03 · Sin lógica de negocio: llama a CrearPerfilUseCase y publica el estado. Lo llenado (tipos, nombre, apellidos y
/// la foto) vive solo en memoria (§3.6).
@MainActor
@Observable
public final class CrearPerfilViewModel {
    public var nombre: String
    public var apellidos: String
    /// Los del paso «¿Cómo participas?».
    public var tipos: Set<TipoDePerfil>
    public private(set) var foto: FotoOriginal?
    public private(set) var estado: EstadoDeCrearPerfil = .editando(errores: [])

    private let crear: CrearPerfilUseCase
    private let descargarPrecarga: DescargarFotoDePrecargaUseCase
    private let urlDeFotoPrecargada: String?

    public init(crear: CrearPerfilUseCase, descargarPrecarga: DescargarFotoDePrecargaUseCase, precarga: DatosDePerfilPrecargados) {
        self.crear = crear
        self.descargarPrecarga = descargarPrecarga
        self.nombre = precarga.nombre
        self.apellidos = precarga.apellidos
        self.tipos = precarga.tipos
        self.urlDeFotoPrecargada = precarga.urlDeFoto
    }

    /// CA-5: «Obligatoria» u «Opcional» junto a la foto.
    public var fotoEsObligatoria: Bool { ValidadorDePerfil.fotoEsObligatoria(tipos: tipos) }

    public var errores: [ErrorDePerfil] {
        if case let .editando(errores) = estado { return errores }
        return []
    }

    /// CA-4: la foto de Google, si la hay. Sin red queda vacía y no bloquea (§3.6).
    public func cargarFotoDePrecarga() async {
        guard foto == nil, let precargada = await descargarPrecarga.ejecutar(url: urlDeFotoPrecargada), foto == nil else { return }
        foto = precargada
    }

    public func elegirFoto(_ bytes: [UInt8]) {
        foto = FotoOriginal(bytes: bytes)
        if case .editando = estado { estado = .editando(errores: []) }
    }

    public func quitarFoto() {
        foto = nil
    }

    public func guardar() async {
        guard estado != .guardando else { return }
        estado = .guardando
        do {
            switch try await crear.ejecutar(DatosDePerfil(nombre: nombre, apellidos: apellidos, tipos: tipos, foto: foto)) {
            case let .creado(perfil), let .yaExistia(perfil):
                estado = .guardado(perfil)
            }
        } catch let error as ErroresDeValidacionDePerfil {
            estado = .editando(errores: error.errores)
        } catch {
            estado = .error(error as? ErrorDePerfil ?? .desconocido)
        }
    }

    /// CA-8: repite con lo mismo que se llenó (la RPC es idempotente, CP-173f).
    public func reintentar() async {
        await guardar()
    }
}
