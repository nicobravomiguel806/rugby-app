// C-03 · El perfil de una cuenta (uno por `auth.uid()`, CA-9). `rutaDeFoto` es la ruta del objeto en el bucket privado
// `avatars` («<uid>/<uuid>.jpg»), nunca una URL (CA-6, ADR 0012). Espejo en Android: domain/.../cuentas/Perfil.kt.

public struct Perfil: Equatable, Sendable {
    public let usuarioId: String
    public let nombre: String
    public let apellidos: String
    public let tipos: Set<TipoDePerfil>
    public let rutaDeFoto: String?

    public init(usuarioId: String, nombre: String, apellidos: String, tipos: Set<TipoDePerfil>, rutaDeFoto: String?) {
        self.usuarioId = usuarioId
        self.nombre = nombre
        self.apellidos = apellidos
        self.tipos = tipos
        self.rutaDeFoto = rutaDeFoto
    }
}

/// Respuesta de la RPC `crear_perfil`: `creado = false` si el perfil ya existía (otro dispositivo o respuesta perdida).
public struct PerfilGuardado: Equatable, Sendable {
    public let perfil: Perfil
    public let creado: Bool

    public init(perfil: Perfil, creado: Bool) {
        self.perfil = perfil
        self.creado = creado
    }
}

public enum ResultadoDeCrearPerfil: Equatable, Sendable {
    case creado(Perfil)
    /// Ya había un perfil para la cuenta: se muestra ese y no se crea otro (CA-9).
    case yaExistia(Perfil)
}

/// Candado de CA-7 (P-2).
public enum EstadoDelPerfil: Equatable, Sendable {
    case listo
    case hayQueCrearlo
    /// Sin red y sin la marca de perfil confirmado de ese usuario.
    case sinConexion
}
