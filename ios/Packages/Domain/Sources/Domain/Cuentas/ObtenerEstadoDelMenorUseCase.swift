// C-05 · ¿Cómo funciona la cuenta de la sesión? (D-5, D-9, D-11, P-6; CP-017, CP-229). Adulto → `.noAplica`. Menor, o
// edad desconocida (P-6) → según sus tutores vigentes: ninguno → `.sinTutor` (funciona como Fan); alguno autorizado →
// `.autorizado`; si no → `.faltaAutorizacion`. Un vínculo terminado no cuenta.
// Espejo en Android: domain/.../cuentas/ObtenerEstadoDelMenorUseCase.kt.

public struct ObtenerEstadoDelMenorUseCase: Sendable {
    private let perfil: RepositorioDePerfil
    private let tutela: RepositorioDeTutela
    private let reloj: RelojCivil
    private let calculadora: CalculadoraDeEdad

    public init(perfil: RepositorioDePerfil, tutela: RepositorioDeTutela, reloj: RelojCivil,
                calculadora: CalculadoraDeEdad = CalculadoraDeEdad()) {
        self.perfil = perfil
        self.tutela = tutela
        self.reloj = reloj
        self.calculadora = calculadora
    }

    public func ejecutar() async throws -> EstadoDelMenor {
        let fecha = try await perfil.perfilPropio()?.fechaDeNacimiento
        if calculadora.etapa(nacimiento: fecha, hoy: reloj.hoyEnMexico()) == .adulto { return .noAplica }
        let tutores = try await tutela.misVinculos().filter { $0.rol == .soyMenor && $0.estado != .terminado }
        if tutores.isEmpty { return .sinTutor }
        return tutores.contains { $0.estado == .autorizado } ? .autorizado : .faltaAutorizacion
    }
}
