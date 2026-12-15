package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Tipos de perfil (domain-model.md §1). Son declarativos y no dan permisos (D-1, CA-3).
 * `valorCrudo` coincide con `public.tipo_perfil` del servidor. Espejo en iOS: Domain/Cuentas/TipoDePerfil.swift.
 */
enum class TipoDePerfil(val valorCrudo: String) {
    FAN("fan"),
    JUGADOR("jugador"),
    ENTRENADOR("entrenador"),
    MANAGER("manager"),
    MEDICO("medico"),
    ARBITRO("arbitro"),
    PADRE("padre"),
    ;

    /** Fan es el tipo por defecto y el único con el que la foto es opcional (CA-2, CA-5). */
    val esFan: Boolean get() = this == FAN

    companion object {
        /** Orden fijo para mostrar los chips: el de `public.tipo_perfil`. */
        val ordenParaMostrar: List<TipoDePerfil> = entries.toList()
    }
}
