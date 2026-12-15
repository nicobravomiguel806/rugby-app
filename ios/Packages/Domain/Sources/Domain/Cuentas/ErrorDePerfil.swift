// C-03 · Errores al crear el perfil. Los seis primeros son de validación (Domain); los demás los traduce Data.
// Espejo en Android: domain/.../cuentas/ErrorDePerfil.kt.

public enum ErrorDePerfil: Error, Equatable, Sendable {
    case nombreInvalido
    case apellidosInvalidos
    case sinTipos
    case fotoObligatoria
    case fotoDemasiadoGrande
    case formatoNoAdmitido
    case sinConexion
    case sinSesion
    case avisoNoAceptado
    /// La foto no se pudo decodificar o re-codificar en el dispositivo.
    case fotoNoProcesable
    case desconocido
}

/// Todos los errores de validación del perfil, en orden fijo: nombre, apellidos, tipos, foto (CP-171g).
public struct ErroresDeValidacionDePerfil: Error, Equatable, Sendable {
    public let errores: [ErrorDePerfil]

    public init(errores: [ErrorDePerfil]) {
        self.errores = errores
    }
}
