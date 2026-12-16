// C-05 · Capturar la fecha de nacimiento de un perfil que no la tiene (D-1, D-3, P-7; CP-222d, CP-233). Valida sin red
// con el «hoy» de la CDMX y después la guarda en el servidor, que solo la acepta una vez (D-10). Nada se guarda en el
// dispositivo. Lanza el `ErrorDePerfil` de la validación o del repositorio.
// Espejo en Android: domain/.../cuentas/RegistrarFechaDeNacimientoUseCase.kt.

public struct RegistrarFechaDeNacimientoUseCase: Sendable {
    private let validador: ValidadorDeFechaDeNacimiento
    private let repositorio: RepositorioDePerfil
    private let reloj: RelojCivil

    public init(validador: ValidadorDeFechaDeNacimiento, repositorio: RepositorioDePerfil, reloj: RelojCivil) {
        self.validador = validador
        self.repositorio = repositorio
        self.reloj = reloj
    }

    public func ejecutar(_ fecha: FechaCivil?) async throws {
        if let error = validador.validar(fecha, hoy: reloj.hoyEnMexico()) { throw error }
        guard let fecha else { throw ErrorDePerfil.fechaObligatoria }
        try await repositorio.registrarFechaDeNacimiento(fecha)
    }
}
