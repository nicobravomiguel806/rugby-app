// C-05 · El tutor vigente corrige la fecha de nacimiento del menor (D-10, P-8; CP-231). Valida sin red con la misma
// regla que la captura (mínimo 13 años): esos errores llegan como `ErrorDePerfil`. El servidor exige que sea su tutor
// vigente (`ErrorDeTutela.noEresTutor`). Si con la fecha nueva el menor resulta adulto, la tutela termina sola.
// Espejo en Android: domain/.../cuentas/CorregirFechaDelMenorUseCase.kt.

public struct CorregirFechaDelMenorUseCase: Sendable {
    private let validador: ValidadorDeFechaDeNacimiento
    private let repositorio: RepositorioDeTutela
    private let reloj: RelojCivil

    public init(validador: ValidadorDeFechaDeNacimiento, repositorio: RepositorioDeTutela, reloj: RelojCivil) {
        self.validador = validador
        self.repositorio = repositorio
        self.reloj = reloj
    }

    public func ejecutar(menorId: String, fecha: FechaCivil) async throws {
        if let error = validador.validar(fecha, hoy: reloj.hoyEnMexico()) { throw error }
        try await repositorio.corregirFecha(menorId: menorId, fecha: fecha)
    }
}
