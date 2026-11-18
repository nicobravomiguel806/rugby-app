import Domain

/// C-03 · Textos visibles del perfil. Son presentación, no reglas de negocio. El de CA-8 es el de domain-model.md §1 (P-3).
/// Espejo en Android: presentation/.../cuentas/TextosDePerfil.kt.
enum TextosDePerfil {
    static let sinConexionAlArrancar = "Necesitas conexión para crear tu perfil"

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
        }
    }
}
