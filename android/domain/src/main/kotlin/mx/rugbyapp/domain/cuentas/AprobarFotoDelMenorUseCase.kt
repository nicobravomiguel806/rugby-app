package mx.rugbyapp.domain.cuentas

/**
 * C-05 · D-6 / P-4: el tutor vigente aprueba la foto del menor; desde entonces también la ve el staff de su equipo
 * (CP-232). Solo se aprueba la foto que el tutor vio: «Perfil del menor» la lee antes con [LeerFotoDelMenorUseCase] y
 * manda su ruta; si el menor la cambió, el servidor responde `FotoCambio` (H-1).
 * Espejo en iOS: Domain/Cuentas/AprobarFotoDelMenorUseCase.swift.
 */
class AprobarFotoDelMenorUseCase(private val repositorio: RepositorioDeTutela) {
    suspend fun ejecutar(menorId: String, ruta: String) = repositorio.aprobarFoto(menorId, ruta)
}

/** La foto del menor tal como se le mostró al tutor: su ruta y sus bytes. */
class FotoDelMenor(val ruta: String, val bytes: ByteArray) {
    override fun equals(other: Any?) = other is FotoDelMenor && other.ruta == ruta && other.bytes.contentEquals(bytes)
    override fun hashCode() = 31 * ruta.hashCode() + bytes.contentHashCode()
    override fun toString() = "FotoDelMenor(ruta=$ruta, bytes=${bytes.size})"
}

/**
 * H-1 · La foto actual del menor para que el tutor la vea antes de aprobarla. Lee la ruta (`profiles.photo_path`) y los
 * bytes con la RLS de siempre (`puede_ver_foto`). `null` si no tiene foto o no se pudo leer: sin foto no hay qué aprobar.
 */
class LeerFotoDelMenorUseCase(
    private val repositorio: RepositorioDeTutela,
    private val leerFoto: LeerFotoDePerfilUseCase,
) {
    suspend fun ejecutar(menorId: String): FotoDelMenor? {
        val ruta = try {
            repositorio.rutaDeFotoDelMenor(menorId)
        } catch (e: kotlin.coroutines.cancellation.CancellationException) {
            throw e
        } catch (_: Exception) {
            null
        } ?: return null
        val bytes = leerFoto.ejecutar(ruta) ?: return null
        return FotoDelMenor(ruta, bytes)
    }
}
