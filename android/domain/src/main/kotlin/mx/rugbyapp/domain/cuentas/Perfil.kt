package mx.rugbyapp.domain.cuentas

/**
 * C-03 · El perfil de una cuenta (uno por `auth.uid()`, CA-9). `rutaDeFoto` es la ruta del objeto en el bucket privado
 * `avatars` («<uid>/<uuid>.jpg»), nunca una URL (CA-6, ADR 0012). Espejo en iOS: Domain/Cuentas/Perfil.swift.
 */
data class Perfil(
    val usuarioId: String,
    val nombre: String,
    val apellidos: String,
    val tipos: Set<TipoDePerfil>,
    val rutaDeFoto: String?,
    /** C-05 · `null` en los perfiles creados antes de C-05: se pide al entrar (D-1). */
    val fechaDeNacimiento: FechaCivil? = null,
)

/** Respuesta de la RPC `crear_perfil`: `creado = false` si el perfil ya existía (otro dispositivo o respuesta perdida). */
data class PerfilGuardado(val perfil: Perfil, val creado: Boolean)

sealed class ResultadoDeCrearPerfil {
    data class Creado(val perfil: Perfil) : ResultadoDeCrearPerfil()
    /** Ya había un perfil para la cuenta: se muestra ese y no se crea otro (CA-9). */
    data class YaExistia(val perfil: Perfil) : ResultadoDeCrearPerfil()
}

/** Candado de CA-7 (P-2). `SIN_CONEXION`: sin red y sin la marca de perfil confirmado de ese usuario. */
enum class EstadoDelPerfil { LISTO, HAY_QUE_CREARLO, SIN_CONEXION }
