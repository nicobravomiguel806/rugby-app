// C-03 · Puerto del procesado de la foto en el dispositivo (ADR 0012): recorte del cuadrado central (P-4), 512 × 512 y
// un JPEG nuevo sin metadatos, aunque la original ya sea JPEG (condición del PO para R-3).
// Implementación: Data/Cuentas/ProcesadorDeFotoImageIO. Espejo en Android: domain/.../cuentas/ProcesadorDeFoto.kt.

public protocol ProcesadorDeFoto: Sendable {
    /// Lanza `ErrorDePerfil.fotoNoProcesable` si no puede decodificar o re-codificar la foto.
    func procesar(_ foto: FotoOriginal) throws -> FotoProcesada
}
