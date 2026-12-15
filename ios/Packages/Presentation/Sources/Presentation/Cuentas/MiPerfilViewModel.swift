import Observation
import Domain

/// C-03 · «Mi perfil» simplificado (P-6): foto, nombre y tipos. La foto se descarga con la sesión (CA-6).
/// C-05 · Suma la fila «Vincular a mi hijo» (adulto) o «Vincular a mi tutor» (menor) y, para el menor sin tutor, el aviso
/// de que funciona como Fan (§3.8). La etapa la da `CalculadoraDeEdad` con el «hoy» de la CDMX (P-6: sin fecha = menor).
/// Espejo en Android: presentation/.../cuentas/MiPerfilViewModel.kt.
@MainActor
@Observable
public final class MiPerfilViewModel {
    public let perfil: Perfil
    public private(set) var foto: [UInt8]?
    public private(set) var estadoDelMenor: EstadoDelMenor?

    private let leerFoto: LeerFotoDePerfilUseCase
    private let reloj: RelojCivil?
    private let obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase?

    public init(perfil: Perfil, leerFoto: LeerFotoDePerfilUseCase, reloj: RelojCivil? = nil,
                obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase? = nil) {
        self.perfil = perfil
        self.leerFoto = leerFoto
        self.reloj = reloj
        self.obtenerEstadoDelMenor = obtenerEstadoDelMenor
    }

    public var nombreCompleto: String { "\(perfil.nombre) \(perfil.apellidos)" }
    /// En el orden fijo de los chips.
    public var tipos: [TipoDePerfil] { TipoDePerfil.ordenParaMostrar.filter(perfil.tipos.contains) }

    /// C-05 · `nil` si la App no conectó la tutela (pruebas de C-03).
    public var esAdulto: Bool? {
        guard let reloj else { return nil }
        return CalculadoraDeEdad().etapa(nacimiento: perfil.fechaDeNacimiento, hoy: reloj.hoyEnMexico()) == .adulto
    }

    public var filaDeVincular: String? { esAdulto.map(TextosDeTutela.vincular(esAdulto:)) }
    public var avisoDelMenor: String? { estadoDelMenor == .sinTutor ? TextosDeTutela.menorSinTutor : nil }

    public func cargarFoto() async {
        guard foto == nil, let ruta = perfil.rutaDeFoto else { return }
        foto = await leerFoto.ejecutar(ruta: ruta)
    }

    /// C-05 · Del servidor (D-12); sin red no se muestra el aviso.
    public func cargarEstadoDelMenor() async {
        guard esAdulto == false, let obtenerEstadoDelMenor else { return }
        estadoDelMenor = try? await obtenerEstadoDelMenor.ejecutar()
    }
}
