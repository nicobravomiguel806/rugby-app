package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Puerto del procesado de la foto en el dispositivo (ADR 0012): recorte del cuadrado central (P-4), 512 × 512 y
 * un JPEG nuevo sin metadatos, aunque la original ya sea JPEG (condición del PO para R-3).
 * Implementación: :data/cuentas/ProcesadorDeFotoAndroid. Espejo en iOS: Domain/Cuentas/ProcesadorDeFoto.swift.
 */
interface ProcesadorDeFoto {
    /** Lanza `ErrorDePerfil.FotoNoProcesable` si no puede decodificar o re-codificar la foto. */
    fun procesar(foto: FotoOriginal): FotoProcesada
}
