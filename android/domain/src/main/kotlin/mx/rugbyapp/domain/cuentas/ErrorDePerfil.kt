package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Errores al crear el perfil. Los seis primeros son de validación (Domain); los demás los traduce Data.
 * Espejo en iOS: Domain/Cuentas/ErrorDePerfil.swift.
 */
sealed class ErrorDePerfil : Exception() {
    data object NombreInvalido : ErrorDePerfil()
    data object ApellidosInvalidos : ErrorDePerfil()
    data object SinTipos : ErrorDePerfil()
    data object FotoObligatoria : ErrorDePerfil()
    data object FotoDemasiadoGrande : ErrorDePerfil()
    data object FormatoNoAdmitido : ErrorDePerfil()
    data object SinConexion : ErrorDePerfil()
    data object SinSesion : ErrorDePerfil()
    data object AvisoNoAceptado : ErrorDePerfil()
    /** La foto no se pudo decodificar o re-codificar en el dispositivo. */
    data object FotoNoProcesable : ErrorDePerfil()
    data object Desconocido : ErrorDePerfil()
}

/** Todos los errores de validación del perfil, en orden fijo: nombre, apellidos, tipos, foto (CP-171g). */
class ErroresDeValidacionDePerfil(val errores: List<ErrorDePerfil>) : Exception() {
    override fun equals(other: Any?) = other is ErroresDeValidacionDePerfil && other.errores == errores
    override fun hashCode() = errores.hashCode()
    override fun toString() = "ErroresDeValidacionDePerfil($errores)"
}
