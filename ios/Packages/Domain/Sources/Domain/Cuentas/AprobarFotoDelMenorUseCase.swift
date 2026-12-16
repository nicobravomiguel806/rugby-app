// C-05 · D-6 / P-4: el tutor vigente aprueba la foto del menor; desde entonces también la ve el staff de su equipo
// (CP-232). Solo se aprueba la foto que el tutor vio: «Perfil del menor» la lee antes con `LeerFotoDelMenorUseCase` y
// manda su ruta; si el menor la cambió, el servidor responde `fotoCambio` (H-1).
// Espejo en Android: domain/.../cuentas/AprobarFotoDelMenorUseCase.kt.

public struct AprobarFotoDelMenorUseCase: Sendable {
    private let repositorio: RepositorioDeTutela

    public init(repositorio: RepositorioDeTutela) {
        self.repositorio = repositorio
    }

    public func ejecutar(menorId: String, ruta: String) async throws {
        try await repositorio.aprobarFoto(menorId: menorId, ruta: ruta)
    }
}

/// La foto del menor tal como se le mostró al tutor: su ruta y sus bytes.
public struct FotoDelMenor: Equatable, Sendable {
    public let ruta: String
    public let bytes: [UInt8]

    public init(ruta: String, bytes: [UInt8]) {
        self.ruta = ruta
        self.bytes = bytes
    }
}

/// H-1 · La foto actual del menor para que el tutor la vea antes de aprobarla. Lee la ruta (`profiles.photo_path`) y los
/// bytes con la RLS de siempre (`puede_ver_foto`). `nil` si no tiene foto o no se pudo leer: sin foto no hay qué aprobar.
public struct LeerFotoDelMenorUseCase: Sendable {
    private let repositorio: RepositorioDeTutela
    private let leerFoto: LeerFotoDePerfilUseCase

    public init(repositorio: RepositorioDeTutela, leerFoto: LeerFotoDePerfilUseCase) {
        self.repositorio = repositorio
        self.leerFoto = leerFoto
    }

    public func ejecutar(menorId: String) async -> FotoDelMenor? {
        guard let ruta = try? await repositorio.rutaDeFotoDelMenor(menorId: menorId),
              let bytes = await leerFoto.ejecutar(ruta: ruta) else { return nil }
        return FotoDelMenor(ruta: ruta, bytes: bytes)
    }
}
