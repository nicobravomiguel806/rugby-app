package mx.rugbyapp.presentation.cuentas

import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.RolEnVinculo
import mx.rugbyapp.domain.cuentas.Vinculo

/**
 * C-05 · Textos visibles de la tutela (§3.8, P-15). Son presentación, no reglas de negocio.
 * Espejo en iOS: Presentation/Cuentas/TextosDeTutela.swift.
 */
object TextosDeTutela {
    const val POR_QUE_LA_FECHA = "La necesitamos para proteger a los menores de edad"
    const val SIN_CONEXION_AL_GUARDAR_LA_FECHA = "No pudimos guardar tu fecha. Revisa tu conexión"
    const val MENOR_SIN_TUTOR = "Funcionas como Fan hasta que tu mamá, papá o tutor se vincule y te autorice"
    const val COMPARTELO = "Compártelo solo con tu hijo o hija"
    const val COMPARTELO_EL_MENOR = "Compártelo solo con tu mamá, papá o tutor"

    fun vincular(esAdulto: Boolean) = if (esAdulto) "Vincular a mi hijo" else "Vincular a mi tutor"

    fun mensajeDe(error: ErrorDeTutela): String = when (error) {
        ErrorDeTutela.FormatoInvalido -> "El código tiene 6 letras y números"
        ErrorDeTutela.CodigoInvalido -> "Código inválido o vencido"
        ErrorDeTutela.DemasiadosIntentos -> "Demasiados intentos. Espera una hora e inténtalo de nuevo"
        ErrorDeTutela.TutorSinAviso -> "Para vincularte, primero acepta el Aviso de Privacidad"
        ErrorDeTutela.LimiteDeTutores -> "Este menor ya tiene 2 tutores"
        ErrorDeTutela.SinFechaDeNacimiento -> "Primero registra tu fecha de nacimiento"
        ErrorDeTutela.NoEresTutor -> "Ya no eres tutor de esta persona"
        ErrorDeTutela.FotoCambio -> "La foto cambió. Revisa la nueva antes de aprobarla"
        ErrorDeTutela.MenorDe13 -> "Con esa fecha tendría menos de 13 años"
        ErrorDeTutela.SinConexion -> "No pudimos completar la vinculación. Revisa tu conexión"
        ErrorDeTutela.Servidor -> "Algo salió mal. Inténtalo de nuevo"
    }

    /** La fila de Mis vínculos (§3.8). */
    fun descripcionDe(vinculo: Vinculo): String {
        val nombre = if (vinculo.nombre.isEmpty()) "" else "${vinculo.nombre} ${vinculo.apellidos}".trim()
        return when (vinculo.rol to vinculo.estado) {
            RolEnVinculo.SOY_TUTOR to EstadoDelVinculo.FALTA_AUTORIZACION -> "$nombre · Falta tu autorización"
            RolEnVinculo.SOY_TUTOR to EstadoDelVinculo.AUTORIZADO, RolEnVinculo.SOY_MENOR to EstadoDelVinculo.AUTORIZADO -> "$nombre · Autorizado"
            // El servidor ya no muestra su nombre al ex tutor (D-9).
            RolEnVinculo.SOY_TUTOR to EstadoDelVinculo.TERMINADO ->
                if (nombre.isEmpty()) "Cumplió 18 años y ya administra su cuenta" else "$nombre cumplió 18 años y ya administra su cuenta"
            RolEnVinculo.SOY_MENOR to EstadoDelVinculo.FALTA_AUTORIZACION -> "Esperando la autorización de $nombre"
            else -> "Ya administras tu cuenta"
        }
    }

    fun estadoDe(estado: EstadoDelVinculo) = when (estado) {
        EstadoDelVinculo.FALTA_AUTORIZACION -> "Falta tu autorización"
        EstadoDelVinculo.AUTORIZADO -> "Autorizado"
        EstadoDelVinculo.TERMINADO -> "Ya administra su cuenta"
    }

    fun edad(anios: Int) = if (anios == 1) "1 año" else "$anios años"

    /** «Vence el 16 de diciembre, 12:30 p.m.» en la zona del teléfono. */
    fun vence(fecha: Instant, zona: ZoneId): String =
        "Vence el " + DateTimeFormatter.ofPattern("d 'de' MMMM, h:mm a", Locale.forLanguageTag("es-MX")).withZone(zona).format(fecha)
}
