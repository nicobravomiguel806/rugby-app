package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Reglas de «Nombre y apellidos del perfil», «Tipos de perfil» y «Foto del perfil» (domain-model.md §1).
 * Espejo en iOS: Domain/Cuentas/ValidadorDePerfil.swift.
 */
class ValidadorDePerfil {
    /** Todos los errores a la vez, en orden: nombre, apellidos, tipos, foto. Vacío si los datos son válidos. */
    fun validar(datos: DatosDePerfil): List<ErrorDePerfil> = buildList {
        if (!longitudValida(datos.nombre)) add(ErrorDePerfil.NombreInvalido)
        if (!longitudValida(datos.apellidos)) add(ErrorDePerfil.ApellidosInvalidos)
        if (datos.tipos.isEmpty()) add(ErrorDePerfil.SinTipos)
        val foto = datos.foto
        if (foto != null) {
            if (foto.bytes.size > TAMANO_MAXIMO_DE_FOTO) add(ErrorDePerfil.FotoDemasiadoGrande)
            if (foto.formato == null) add(ErrorDePerfil.FormatoNoAdmitido)
        } else if (fotoEsObligatoria(datos.tipos)) {
            add(ErrorDePerfil.FotoObligatoria)
        }
    }

    /** Nombre y apellidos sin espacios al inicio y al final (P-7); los tipos sin cambios. */
    fun normalizar(datos: DatosDePerfil) = DatosDePerfilNormalizados(
        nombre = TextoDeUsuario.recortar(datos.nombre),
        apellidos = TextoDeUsuario.recortar(datos.apellidos),
        tipos = datos.tipos,
    )

    companion object {
        const val LONGITUD_MINIMA = 1
        const val LONGITUD_MAXIMA = 50
        /** 5 MB (CA-5). */
        const val TAMANO_MAXIMO_DE_FOTO = 5 * 1024 * 1024
        /** Lado en píxeles de la foto procesada (CA-5). */
        const val LADO_DE_FOTO = 512

        /** CA-5: la foto es obligatoria si hay algún tipo distinto de Fan. La pantalla de datos lo usa para «Obligatoria». */
        fun fotoEsObligatoria(tipos: Set<TipoDePerfil>): Boolean = tipos.any { !it.esFan }

        internal fun longitudValida(texto: String): Boolean =
            TextoDeUsuario.puntosDeCodigo(TextoDeUsuario.recortar(texto)) in LONGITUD_MINIMA..LONGITUD_MAXIMA
    }
}
