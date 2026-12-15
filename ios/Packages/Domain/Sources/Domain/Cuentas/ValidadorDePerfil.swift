// C-03 · Reglas de «Nombre y apellidos del perfil», «Tipos de perfil» y «Foto del perfil» (domain-model.md §1).
// C-05 · Suma la fecha de nacimiento (D-1, D-3) y «Médico» solo para mayores de 18 (D-13).
// Puras: sin Foundation. Espejo en Android: domain/.../cuentas/ValidadorDePerfil.kt.

public struct ValidadorDePerfil: Sendable {
    public static let longitudMinima = 1
    public static let longitudMaxima = 50
    /// 5 MB (CA-5).
    public static let tamanoMaximoDeFoto = 5 * 1024 * 1024
    /// Lado en píxeles de la foto procesada (CA-5).
    public static let ladoDeFoto = 512

    private let validadorDeFecha: ValidadorDeFechaDeNacimiento
    private let calculadora: CalculadoraDeEdad

    public init(validadorDeFecha: ValidadorDeFechaDeNacimiento = ValidadorDeFechaDeNacimiento(),
                calculadora: CalculadoraDeEdad = CalculadoraDeEdad()) {
        self.validadorDeFecha = validadorDeFecha
        self.calculadora = calculadora
    }

    /// Todos los errores a la vez, en orden: nombre, apellidos, tipos, foto, fecha, médico. Vacío si los datos son válidos.
    public func validar(_ datos: DatosDePerfil, hoy: FechaCivil) -> [ErrorDePerfil] {
        var errores: [ErrorDePerfil] = []
        if !Self.longitudValida(datos.nombre) { errores.append(.nombreInvalido) }
        if !Self.longitudValida(datos.apellidos) { errores.append(.apellidosInvalidos) }
        errores += validarTipos(datos.tipos)
        if let foto = datos.foto {
            if foto.bytes.count > Self.tamanoMaximoDeFoto { errores.append(.fotoDemasiadoGrande) }
            if foto.formato == nil { errores.append(.formatoNoAdmitido) }
        } else if Self.fotoEsObligatoria(tipos: datos.tipos) {
            errores.append(.fotoObligatoria)
        }
        if let errorDeFecha = validadorDeFecha.validar(datos.fechaDeNacimiento, hoy: hoy) { errores.append(errorDeFecha) }
        if datos.tipos.contains(.medico) && !medicoPermitido(fechaDeNacimiento: datos.fechaDeNacimiento, hoy: hoy) {
            errores.append(.medicoMenorDeEdad)
        }
        return errores
    }

    /// Solo la regla de los tipos (al menos uno). La usa la pantalla «¿Cómo participas?», que todavía no tiene fecha.
    public func validarTipos(_ tipos: Set<TipoDePerfil>) -> [ErrorDePerfil] {
        tipos.isEmpty ? [.sinTipos] : []
    }

    /// D-13 · El tipo Médico exige ser adulto con fecha conocida. La pantalla lo usa para desactivar el chip.
    public func medicoPermitido(fechaDeNacimiento: FechaCivil?, hoy: FechaCivil) -> Bool {
        calculadora.etapa(nacimiento: fechaDeNacimiento, hoy: hoy) == .adulto
    }

    /// Nombre y apellidos sin espacios al inicio y al final (P-7); los tipos y la fecha sin cambios.
    public func normalizar(_ datos: DatosDePerfil) -> DatosDePerfilNormalizados {
        DatosDePerfilNormalizados(
            nombre: TextoDeUsuario.recortar(datos.nombre),
            apellidos: TextoDeUsuario.recortar(datos.apellidos),
            tipos: datos.tipos,
            fechaDeNacimiento: datos.fechaDeNacimiento
        )
    }

    /// CA-5: la foto es obligatoria si hay algún tipo distinto de Fan. La pantalla de datos lo usa para «Obligatoria».
    public static func fotoEsObligatoria(tipos: Set<TipoDePerfil>) -> Bool {
        tipos.contains { !$0.esFan }
    }

    static func longitudValida(_ texto: String) -> Bool {
        let longitud = TextoDeUsuario.puntosDeCodigo(TextoDeUsuario.recortar(texto))
        return longitud >= longitudMinima && longitud <= longitudMaxima
    }
}
