import Observation
import Domain

/// C-05 · Estado de «Tu fecha de nacimiento» (gate de D-1, §3.8; CP-222, CP-233, CP-234).
/// Espejo en Android: presentation/.../cuentas/FechaDeNacimientoViewModel.kt.
public enum EstadoDeFechaDeNacimiento: Equatable, Sendable {
    case editando(error: ErrorDePerfil?)
    case guardando
    /// Guardada, o ya la había guardado otro dispositivo (la App vuelve a leer el perfil, §3.6).
    case guardada
    /// Sin red o error del servidor: «Reintentar» conserva la fecha elegida.
    case error(ErrorDePerfil)
}

/// C-05 · Sin lógica de negocio: valida y guarda con `RegistrarFechaDeNacimientoUseCase`. La fecha vive solo en memoria.
@MainActor
@Observable
public final class FechaDeNacimientoViewModel {
    public private(set) var fecha: FechaCivil?
    public private(set) var estado: EstadoDeFechaDeNacimiento = .editando(error: nil)

    private let registrar: RegistrarFechaDeNacimientoUseCase
    private let reloj: RelojCivil

    public init(registrar: RegistrarFechaDeNacimientoUseCase, reloj: RelojCivil) {
        self.registrar = registrar
        self.reloj = reloj
    }

    /// R-1 · Lo que propone «Usar esta fecha»: hoy − 18 años con el hoy de la CDMX.
    public var fechaPropuesta: FechaCivil { PropuestaDeFecha.desde(hoy: reloj.hoyEnMexico()) }

    /// P-7: con menos de 13 la pantalla muestra el mensaje de C-10 y la salida «Cerrar sesión».
    public var esMenorDe13: Bool { estado == .editando(error: .menorDe13) }

    public func elegir(anio: Int, mes: Int, dia: Int) {
        fecha = FechaCivil(anio: anio, mes: mes, dia: dia)
        if case .editando = estado { estado = .editando(error: nil) }
    }

    public func guardar() async {
        guard estado != .guardando, estado != .guardada else { return }
        estado = .guardando
        do {
            try await registrar.ejecutar(fecha)
            estado = .guardada
        } catch let error as ErrorDePerfil {
            switch error {
            case .fechaObligatoria, .fechaFutura, .fechaFueraDeRango, .menorDe13: estado = .editando(error: error)
            case .fechaYaRegistrada: estado = .guardada
            default: estado = .error(error)
            }
        } catch {
            estado = .error(.desconocido)
        }
    }

    public func reintentar() async {
        await guardar()
    }
}
