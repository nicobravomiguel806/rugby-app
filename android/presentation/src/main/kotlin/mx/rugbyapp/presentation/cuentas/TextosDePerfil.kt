package mx.rugbyapp.presentation.cuentas

import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil

/**
 * C-03 · Textos visibles del perfil. Son presentación, no reglas de negocio. El de CA-8 es el de domain-model.md §1 (P-3).
 * Espejo en iOS: Presentation/Cuentas/TextosDePerfil.swift.
 */
object TextosDePerfil {
    const val SIN_CONEXION_AL_ARRANCAR = "Necesitas conexión para crear tu perfil"

    fun nombreDe(tipo: TipoDePerfil): String = when (tipo) {
        TipoDePerfil.FAN -> "Fan"
        TipoDePerfil.JUGADOR -> "Jugador"
        TipoDePerfil.ENTRENADOR -> "Entrenador"
        TipoDePerfil.MANAGER -> "Manager"
        TipoDePerfil.MEDICO -> "Médico"
        TipoDePerfil.ARBITRO -> "Árbitro"
        TipoDePerfil.PADRE -> "Padre / Tutor"
    }

    fun mensajeDe(error: ErrorDePerfil): String = when (error) {
        ErrorDePerfil.NombreInvalido -> "Escribe tu nombre (de 1 a 50 caracteres)"
        ErrorDePerfil.ApellidosInvalidos -> "Escribe tus apellidos (de 1 a 50 caracteres)"
        ErrorDePerfil.SinTipos -> "Elige al menos un tipo"
        ErrorDePerfil.FotoObligatoria -> "Agrega una foto: es obligatoria si eliges un tipo distinto de Fan"
        ErrorDePerfil.FotoDemasiadoGrande -> "La foto pesa más de 5 MB. Elige otra"
        ErrorDePerfil.FormatoNoAdmitido -> "Usa una foto JPEG, PNG o HEIC"
        ErrorDePerfil.FotoNoProcesable -> "No pudimos usar esa foto. Elige otra"
        ErrorDePerfil.AvisoNoAceptado -> "Para crear tu perfil, acepta el Aviso de Privacidad"
        ErrorDePerfil.SinSesion -> "Tu sesión terminó. Inicia sesión de nuevo"
        ErrorDePerfil.SinConexion, ErrorDePerfil.Desconocido -> "No pudimos crear tu perfil. Revisa tu conexión"
    }
}
