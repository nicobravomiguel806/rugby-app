package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Reglas de «Nombre y apellidos del perfil», «Tipos de perfil» y «Foto del perfil» (domain-model.md §1).
 * C-05 · Suma la fecha de nacimiento (D-1, D-3) y «Médico» solo para mayores de 18 (D-13).
 * Espejo en iOS: Domain/Cuentas/ValidadorDePerfil.swift.
 */
class ValidadorDePerfil(
    private val validadorDeFecha: ValidadorDeFechaDeNacimiento = ValidadorDeFechaDeNacimiento(),
    private val calculadora: CalculadoraDeEdad = CalculadoraDeEdad(),
) {
    /** Todos los errores a la vez, en orden: nombre, apellidos, tipos, foto, fecha, médico. Vacío si los datos son válidos. */
    fun validar(datos: DatosDePerfil, hoy: FechaCivil): List<ErrorDePerfil> = buildList {
        if (!longitudValida(datos.nombre)) add(ErrorDePerfil.NombreInvalido)
        if (!longitudValida(datos.apellidos)) add(ErrorDePerfil.ApellidosInvalidos)
        addAll(validarTipos(datos.tipos))
        val foto = datos.foto
        if (foto != null) {
            if (foto.bytes.size > TAMANO_MAXIMO_DE_FOTO) add(ErrorDePerfil.FotoDemasiadoGrande)
            if (foto.formato == null) add(ErrorDePerfil.FormatoNoAdmitido)
        } else if (fotoEsObligatoria(datos.tipos)) {
            add(ErrorDePerfil.FotoObligatoria)
        }
        validadorDeFecha.validar(datos.fechaDeNacimiento, hoy)?.let { add(it) }
        if (TipoDePerfil.MEDICO in datos.tipos && !medicoPermitido(datos.fechaDeNacimiento, hoy)) {
            add(ErrorDePerfil.MedicoMenorDeEdad)
        }
    }

    /** Solo la regla de los tipos (al menos uno). La usa la pantalla «¿Cómo participas?», que todavía no tiene fecha. */
    fun validarTipos(tipos: Set<TipoDePerfil>): List<ErrorDePerfil> =
        if (tipos.isEmpty()) listOf(ErrorDePerfil.SinTipos) else emptyList()

    /** D-13 · El tipo Médico exige ser adulto con fecha conocida. La pantalla lo usa para desactivar el chip. */
    fun medicoPermitido(fechaDeNacimiento: FechaCivil?, hoy: FechaCivil): Boolean =
        calculadora.etapa(fechaDeNacimiento, hoy) == EtapaDeEdad.ADULTO

    /** Nombre y apellidos sin espacios al inicio y al final (P-7); los tipos y la fecha sin cambios. */
    fun normalizar(datos: DatosDePerfil) = DatosDePerfilNormalizados(
        nombre = TextoDeUsuario.recortar(datos.nombre),
        apellidos = TextoDeUsuario.recortar(datos.apellidos),
        tipos = datos.tipos,
        fechaDeNacimiento = datos.fechaDeNacimiento,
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
