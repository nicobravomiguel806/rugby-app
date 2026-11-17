// C-03 · Lo que la persona llena al crear su perfil (CA-1, CA-4, CA-5) y su versión ya normalizada, que es lo que
// llega al servidor. Espejo en Android: domain/.../cuentas/DatosDePerfil.kt.

public struct DatosDePerfil: Equatable, Sendable {
    public let nombre: String
    public let apellidos: String
    public let tipos: Set<TipoDePerfil>
    public let foto: FotoOriginal?

    public init(nombre: String, apellidos: String, tipos: Set<TipoDePerfil>, foto: FotoOriginal? = nil) {
        self.nombre = nombre
        self.apellidos = apellidos
        self.tipos = tipos
        self.foto = foto
    }
}

/// Nombre y apellidos sin espacios al inicio y al final (P-7) y los tipos. La foto va aparte, como ruta.
public struct DatosDePerfilNormalizados: Equatable, Sendable {
    public let nombre: String
    public let apellidos: String
    public let tipos: Set<TipoDePerfil>

    public init(nombre: String, apellidos: String, tipos: Set<TipoDePerfil>) {
        self.nombre = nombre
        self.apellidos = apellidos
        self.tipos = tipos
    }
}

/// Lo que se prellena en el formulario (CA-2, CA-4, P-5). La foto de Google llega como URL: la baja Data.
public struct DatosDePerfilPrecargados: Equatable, Sendable {
    public let nombre: String
    public let apellidos: String
    public let tipos: Set<TipoDePerfil>
    public let urlDeFoto: String?

    public init(nombre: String, apellidos: String, tipos: Set<TipoDePerfil>, urlDeFoto: String?) {
        self.nombre = nombre
        self.apellidos = apellidos
        self.tipos = tipos
        self.urlDeFoto = urlDeFoto
    }
}
