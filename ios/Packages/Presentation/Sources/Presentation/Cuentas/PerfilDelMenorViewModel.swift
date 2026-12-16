import Observation
import Domain

/// C-05 · Estado del «Perfil del menor» visto por su tutor vigente (§3.8; D-6, D-10, P-4, P-8; CP-231, CP-232).
/// H-1: muestra la foto actual del menor antes de «Aprobar foto» y aprueba esa misma (si cambió, avisa y la recarga).
/// La edad la calcula `CalculadoraDeEdad` con el «hoy» de la CDMX, nunca la View.
/// Espejo en Android: presentation/.../cuentas/PerfilDelMenorViewModel.kt.
public enum AccionDelPerfilDelMenor: Equatable, Sendable {
    case ninguna
    case enCurso
    case fotoAprobada
    case fechaCorregida
    /// P-8: con la fecha nueva cumple 18; la tutela terminó y ya no se ve su perfil.
    case tutelaTerminada
    case error(ErrorDeTutela)
    case errorDeFecha(ErrorDePerfil)
}

@MainActor
@Observable
public final class PerfilDelMenorViewModel {
    public private(set) var menor: Vinculo
    public private(set) var accion: AccionDelPerfilDelMenor = .ninguna
    /// H-1 · La foto que el tutor ve antes de «Aprobar foto»; se aprueba exactamente esta (su ruta).
    public private(set) var foto: FotoDelMenor?

    private let aprobarFoto: AprobarFotoDelMenorUseCase
    private let leerFoto: LeerFotoDelMenorUseCase
    private let corregirFecha: CorregirFechaDelMenorUseCase
    private let reloj: RelojCivil
    private let calculadora = CalculadoraDeEdad()

    public init(menor: Vinculo, aprobarFoto: AprobarFotoDelMenorUseCase, leerFoto: LeerFotoDelMenorUseCase,
                corregirFecha: CorregirFechaDelMenorUseCase, reloj: RelojCivil) {
        self.menor = menor
        self.aprobarFoto = aprobarFoto
        self.leerFoto = leerFoto
        self.corregirFecha = corregirFecha
        self.reloj = reloj
    }

    public var nombreCompleto: String { "\(menor.nombre) \(menor.apellidos)" }
    /// «15 años».
    public var edad: String? {
        menor.fechaDeNacimiento.map { TextosDeTutela.edad(calculadora.edad(nacimiento: $0, hoy: reloj.hoyEnMexico())) }
    }
    public var estado: String { TextosDeTutela.estado(menor.estado) }

    /// R-1 · Lo que propone «Usar esta fecha»: hoy − 18 años con el hoy de la CDMX.
    public var fechaPropuesta: FechaCivil { PropuestaDeFecha.desde(hoy: reloj.hoyEnMexico()) }

    /// P-8: si la fecha nueva lo hace adulto, la App pide confirmar antes (la tutela termina).
    public func terminaLaTutela(con fecha: FechaCivil) -> Bool {
        calculadora.etapa(nacimiento: fecha, hoy: reloj.hoyEnMexico()) == .adulto
    }

    /// Solo se aprueba una foto que esté a la vista (H-1).
    public var puedeAprobarFoto: Bool { foto != nil }

    public func cargarFoto() async {
        foto = await leerFoto.ejecutar(menorId: menor.otraPersonaId)
    }

    public func aprobarLaFoto() async {
        guard accion != .enCurso, let foto else { return }
        accion = .enCurso
        do {
            try await aprobarFoto.ejecutar(menorId: menor.otraPersonaId, ruta: foto.ruta)
            accion = .fotoAprobada
        } catch ErrorDeTutela.fotoCambio {
            accion = .error(.fotoCambio)
            await cargarFoto()
        } catch {
            accion = .error(error as? ErrorDeTutela ?? .servidor)
        }
    }

    public func corregir(a fecha: FechaCivil) async {
        guard accion != .enCurso else { return }
        accion = .enCurso
        do {
            try await corregirFecha.ejecutar(menorId: menor.otraPersonaId, fecha: fecha)
            let termina = terminaLaTutela(con: fecha)
            menor = Vinculo(otraPersonaId: menor.otraPersonaId, nombre: menor.nombre, apellidos: menor.apellidos, rol: menor.rol,
                            estado: termina ? .terminado : menor.estado, fechaDeNacimiento: termina ? nil : fecha)
            accion = termina ? .tutelaTerminada : .fechaCorregida
        } catch let error as ErrorDePerfil {
            accion = .errorDeFecha(error)
        } catch {
            accion = .error(error as? ErrorDeTutela ?? .servidor)
        }
    }
}
