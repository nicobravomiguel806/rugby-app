// C-03 Fase 2 · Fotos fuera de la creación del perfil. Espejo en Android: domain/.../cuentas/FotosDePerfil.kt.
// - Precarga (CA-4, P-5): la foto de Google llega como URL en la sesión y Data la baja (solo https de googleusercontent.com)
//   como `FotoOriginal`, para que pase por el mismo procesado. Sin red, el campo queda vacío y no bloquea (§3.6).
// - «Mi perfil» (P-6): la foto se descarga del bucket privado con la sesión, nunca con una URL pública (CA-6, ADR 0012).

public protocol DescargadorDeFotoDePrecarga: Sendable {
    func descargar(url: String) async throws -> FotoOriginal
}

public protocol LectorDeFotoDePerfil: Sendable {
    /// Los bytes del JPEG guardado en «<uid>/<uuid>.jpg».
    func leer(ruta: String) async throws -> [UInt8]
}

public struct DescargarFotoDePrecargaUseCase: Sendable {
    private let descargador: DescargadorDeFotoDePrecarga

    public init(descargador: DescargadorDeFotoDePrecarga) {
        self.descargador = descargador
    }

    /// `nil` si no hay URL o si no se pudo bajar: la precarga nunca bloquea (§3.6).
    public func ejecutar(url: String?) async -> FotoOriginal? {
        guard let url else { return nil }
        return try? await descargador.descargar(url: url)
    }
}

public struct LeerFotoDePerfilUseCase: Sendable {
    private let lector: LectorDeFotoDePerfil

    public init(lector: LectorDeFotoDePerfil) {
        self.lector = lector
    }

    /// `nil` si no se pudo leer (sin red): «Mi perfil» se muestra sin foto.
    public func ejecutar(ruta: String) async -> [UInt8]? {
        try? await lector.leer(ruta: ruta)
    }
}
