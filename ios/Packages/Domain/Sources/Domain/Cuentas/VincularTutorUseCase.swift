// C-05 · Vincular al tutor y al menor con un código (D-4, D-8, P-2; CP-225, CP-233). Orden (C-05 §3.2):
// 1. normaliza y valida el formato sin red (`formatoInvalido`, no gasta intentos); 2. el servidor canjea el código y
// responde ya traducido; 3. devuelve `.vinculados` o `.yaVinculados` (reintento tras perder la respuesta).
// Espejo en Android: domain/.../cuentas/VincularTutorUseCase.kt.

public struct VincularTutorUseCase: Sendable {
    private let repositorio: RepositorioDeTutela

    public init(repositorio: RepositorioDeTutela) {
        self.repositorio = repositorio
    }

    /// Lanza `ErrorDeTutela`.
    public func ejecutar(codigoEscrito: String) async throws -> ResultadoDeVincular {
        let codigo = try CodigoDeVinculo.desde(codigoEscrito)
        return try await repositorio.vincular(codigo)
    }
}
