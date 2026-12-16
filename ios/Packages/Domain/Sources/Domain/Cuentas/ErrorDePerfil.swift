// C-03 · Errores al crear el perfil. Los seis primeros son de validación (Domain); los demás los traduce Data.
// C-05 · Suma los de la fecha de nacimiento (validación en Domain) y `fechaYaRegistrada` (servidor).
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
    // C-05 · Fecha de nacimiento (D-1, D-3, D-13, P-7).
    case fechaObligatoria
    case fechaFutura
    /// Anterior al 1 de enero de 1900 o un día que no existe.
    case fechaFueraDeRango
    case menorDe13
    /// D-13: el tipo Médico solo para mayores de 18.
    case medicoMenorDeEdad
    /// Ya había otra fecha guardada (otro dispositivo); solo la corrige el tutor o soporte (D-10).
    case fechaYaRegistrada
}

/// Todos los errores de validación del perfil, en orden fijo: nombre, apellidos, tipos, foto, fecha, médico (CP-171g, C-05).
public struct ErroresDeValidacionDePerfil: Error, Equatable, Sendable {
    public let errores: [ErrorDePerfil]

    public init(errores: [ErrorDePerfil]) {
        self.errores = errores
    }
}
