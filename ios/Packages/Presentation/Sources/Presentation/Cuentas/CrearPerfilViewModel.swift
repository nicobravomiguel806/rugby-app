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
    /// C-05 · Obligatoria (D-1). Vive solo en memoria.
    public private(set) var fechaDeNacimiento: FechaCivil?
    public private(set) var estado: EstadoDeCrearPerfil = .editando(errores: [])

    private let crear: CrearPerfilUseCase
    private let descargarPrecarga: DescargarFotoDePrecargaUseCase
    private let urlDeFotoPrecargada: String?
    private let reloj: RelojCivil
    private let validador = ValidadorDePerfil()

    public init(crear: CrearPerfilUseCase, descargarPrecarga: DescargarFotoDePrecargaUseCase, precarga: DatosDePerfilPrecargados,
                reloj: RelojCivil) {
        self.crear = crear
        self.reloj = reloj
        self.descargarPrecarga = descargarPrecarga
        self.nombre = precarga.nombre
        self.apellidos = precarga.apellidos
        self.tipos = precarga.tipos
        self.urlDeFotoPrecargada = precarga.urlDeFoto
    }

    /// CA-5: «Obligatoria» u «Opcional» junto a la foto.
    public var fotoEsObligatoria: Bool { ValidadorDePerfil.fotoEsObligatoria(tipos: tipos) }

    /// R-1 · Lo que propone «Usar esta fecha»: hoy − 18 años con el hoy de la CDMX.
    public var fechaPropuesta: FechaCivil { PropuestaDeFecha.desde(hoy: reloj.hoyEnMexico()) }

    /// C-05 · D-13: con una fecha de 13 a 17 años, Médico se quita con «Solo para mayores de 18».
    public var medicoPermitido: Bool {
        validador.medicoPermitido(fechaDeNacimiento: fechaDeNacimiento, hoy: reloj.hoyEnMexico())
    }

    /// R-4 · «Médico · Solo para mayores de 18» con «Quitar Médico»: solo con una fecha elegida que da menor, o con el
    /// error `medicoMenorDeEdad`; no mientras no hay fecha.
    public var muestraAvisoDeMedicoSoloAdultos: Bool {
        tipos.contains(.medico) && ((fechaDeNacimiento != nil && !medicoPermitido) || errores.contains(.medicoMenorDeEdad))
    }

    /// C-05 · P-7: con menos de 13 se muestra el mensaje de C-10 y la salida «Cerrar sesión».
    public var esMenorDe13: Bool { errores.contains(.menorDe13) }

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

    public func elegirFecha(anio: Int, mes: Int, dia: Int) {
        fechaDeNacimiento = FechaCivil(anio: anio, mes: mes, dia: dia)
        if case .editando = estado { estado = .editando(errores: []) }
    }

    /// C-05 · D-13: quitar el tipo Médico cuando la fecha da menos de 18.
    public func quitarMedico() {
        tipos.remove(.medico)
        if case let .editando(errores) = estado { estado = .editando(errores: errores.filter { $0 != .medicoMenorDeEdad }) }
    }

    public func guardar() async {
        guard estado != .guardando else { return }
        estado = .guardando
        do {
            switch try await crear.ejecutar(DatosDePerfil(nombre: nombre, apellidos: apellidos, tipos: tipos, foto: foto,
                                                         fechaDeNacimiento: fechaDeNacimiento)) {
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
