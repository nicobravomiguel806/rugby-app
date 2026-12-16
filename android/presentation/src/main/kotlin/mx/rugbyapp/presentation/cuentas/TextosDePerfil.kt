package mx.rugbyapp.presentation.cuentas

import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil

/**
 * C-03 · Textos visibles del perfil. Son presentación, no reglas de negocio. El de CA-8 es el de domain-model.md §1 (P-3).
 * Espejo en iOS: Presentation/Cuentas/TextosDePerfil.swift.
 */
object TextosDePerfil {
    const val SIN_CONEXION_AL_ARRANCAR = "Necesitas conexión para crear tu perfil"
    /** C-05 · P-7: los menores de 13 los dará de alta su tutor en C-10. */
    const val MENOR_DE_13 = "Si tienes menos de 13 años, tu mamá, papá o tutor creará tu perfil (próximamente)"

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
        // C-05 · Fecha de nacimiento (D-1, D-3, D-13, P-7).
        ErrorDePerfil.FechaObligatoria -> "Escribe tu fecha de nacimiento"
        ErrorDePerfil.FechaFutura -> "La fecha de nacimiento no puede ser futura"
        ErrorDePerfil.FechaFueraDeRango -> "Revisa la fecha de nacimiento"
        ErrorDePerfil.MenorDe13 -> MENOR_DE_13
        ErrorDePerfil.MedicoMenorDeEdad -> "Médico: solo para mayores de 18"
        ErrorDePerfil.FechaYaRegistrada -> "Tu fecha de nacimiento ya estaba registrada"
    }
}
