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
    // C-05 · Fecha de nacimiento (D-1, D-3, D-13, P-7).
    data object FechaObligatoria : ErrorDePerfil()
    data object FechaFutura : ErrorDePerfil()
    /** Anterior al 1 de enero de 1900 o un día que no existe. */
    data object FechaFueraDeRango : ErrorDePerfil()
    data object MenorDe13 : ErrorDePerfil()
    /** D-13: el tipo Médico solo para mayores de 18. */
    data object MedicoMenorDeEdad : ErrorDePerfil()
    /** Ya había otra fecha guardada (otro dispositivo); solo la corrige el tutor o soporte (D-10). */
    data object FechaYaRegistrada : ErrorDePerfil()
}

/** Todos los errores de validación del perfil, en orden fijo: nombre, apellidos, tipos, foto, fecha, médico (CP-171g, C-05). */
class ErroresDeValidacionDePerfil(val errores: List<ErrorDePerfil>) : Exception() {
    override fun equals(other: Any?) = other is ErroresDeValidacionDePerfil && other.errores == errores
    override fun hashCode() = errores.hashCode()
    override fun toString() = "ErroresDeValidacionDePerfil($errores)"
}
