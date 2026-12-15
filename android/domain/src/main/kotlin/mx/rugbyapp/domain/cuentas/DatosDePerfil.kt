package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Lo que la persona llena al crear su perfil (CA-1, CA-4, CA-5) y su versión ya normalizada, que es lo que
 * llega al servidor. Espejo en iOS: Domain/Cuentas/DatosDePerfil.swift.
 */
data class DatosDePerfil(
    val nombre: String,
    val apellidos: String,
    val tipos: Set<TipoDePerfil>,
    val foto: FotoOriginal? = null,
)

/** Nombre y apellidos sin espacios al inicio y al final (P-7) y los tipos. La foto va aparte, como ruta. */
data class DatosDePerfilNormalizados(val nombre: String, val apellidos: String, val tipos: Set<TipoDePerfil>)

/** Lo que se prellena en el formulario (CA-2, CA-4, P-5). La foto de Google llega como URL: la baja Data. */
data class DatosDePerfilPrecargados(
    val nombre: String,
    val apellidos: String,
    val tipos: Set<TipoDePerfil>,
    val urlDeFoto: String?,
)
