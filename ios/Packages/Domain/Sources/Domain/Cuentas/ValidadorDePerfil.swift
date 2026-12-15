// C-03 · Reglas de «Nombre y apellidos del perfil», «Tipos de perfil» y «Foto del perfil» (domain-model.md §1).
// Puras: sin Foundation. Espejo en Android: domain/.../cuentas/ValidadorDePerfil.kt.

public struct ValidadorDePerfil: Sendable {
    public static let longitudMinima = 1
    public static let longitudMaxima = 50
    /// 5 MB (CA-5).
    public static let tamanoMaximoDeFoto = 5 * 1024 * 1024
    /// Lado en píxeles de la foto procesada (CA-5).
    public static let ladoDeFoto = 512

    public init() {}

    /// Todos los errores a la vez, en orden: nombre, apellidos, tipos, foto. Vacío si los datos son válidos.
    public func validar(_ datos: DatosDePerfil) -> [ErrorDePerfil] {
        var errores: [ErrorDePerfil] = []
        if !Self.longitudValida(datos.nombre) { errores.append(.nombreInvalido) }
        if !Self.longitudValida(datos.apellidos) { errores.append(.apellidosInvalidos) }
        if datos.tipos.isEmpty { errores.append(.sinTipos) }
        if let foto = datos.foto {
            if foto.bytes.count > Self.tamanoMaximoDeFoto { errores.append(.fotoDemasiadoGrande) }
            if foto.formato == nil { errores.append(.formatoNoAdmitido) }
        } else if Self.fotoEsObligatoria(tipos: datos.tipos) {
            errores.append(.fotoObligatoria)
        }
        return errores
    }

    /// Nombre y apellidos sin espacios al inicio y al final (P-7); los tipos sin cambios.
    public func normalizar(_ datos: DatosDePerfil) -> DatosDePerfilNormalizados {
        DatosDePerfilNormalizados(
            nombre: TextoDeUsuario.recortar(datos.nombre),
            apellidos: TextoDeUsuario.recortar(datos.apellidos),
            tipos: datos.tipos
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
