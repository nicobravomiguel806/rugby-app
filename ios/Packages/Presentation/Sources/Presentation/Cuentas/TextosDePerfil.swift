import Domain

/// C-03 · Textos visibles del perfil. Son presentación, no reglas de negocio. El de CA-8 es el de domain-model.md §1 (P-3).
/// Espejo en Android: presentation/.../cuentas/TextosDePerfil.kt.
enum TextosDePerfil {
    static let sinConexionAlArrancar = "Necesitas conexión para crear tu perfil"
    /// C-05 · P-7: los menores de 13 los dará de alta su tutor en C-10.
    static let menorDe13 = "Si tienes menos de 13 años, tu mamá, papá o tutor creará tu perfil (próximamente)"

    static func nombre(de tipo: TipoDePerfil) -> String {
        switch tipo {
        case .fan: return "Fan"
        case .jugador: return "Jugador"
        case .entrenador: return "Entrenador"
        case .manager: return "Manager"
        case .medico: return "Médico"
        case .arbitro: return "Árbitro"
        case .padre: return "Padre / Tutor"
        }
    }

    static func mensaje(de error: ErrorDePerfil) -> String {
        switch error {
        case .nombreInvalido: return "Escribe tu nombre (de 1 a 50 caracteres)"
        case .apellidosInvalidos: return "Escribe tus apellidos (de 1 a 50 caracteres)"
        case .sinTipos: return "Elige al menos un tipo"
        case .fotoObligatoria: return "Agrega una foto: es obligatoria si eliges un tipo distinto de Fan"
        case .fotoDemasiadoGrande: return "La foto pesa más de 5 MB. Elige otra"
        case .formatoNoAdmitido: return "Usa una foto JPEG, PNG o HEIC"
        case .fotoNoProcesable: return "No pudimos usar esa foto. Elige otra"
        case .avisoNoAceptado: return "Para crear tu perfil, acepta el Aviso de Privacidad"
        case .sinSesion: return "Tu sesión terminó. Inicia sesión de nuevo"
        case .sinConexion, .desconocido: return "No pudimos crear tu perfil. Revisa tu conexión"
        // C-05 · Fecha de nacimiento (D-1, D-3, D-13, P-7).
        case .fechaObligatoria: return "Escribe tu fecha de nacimiento"
        case .fechaFutura: return "La fecha de nacimiento no puede ser futura"
        case .fechaFueraDeRango: return "Revisa la fecha de nacimiento"
        case .menorDe13: return menorDe13
        case .medicoMenorDeEdad: return "Médico: solo para mayores de 18"
        case .fechaYaRegistrada: return "Tu fecha de nacimiento ya estaba registrada"
        }
    }
}
