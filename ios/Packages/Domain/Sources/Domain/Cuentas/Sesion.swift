// SP-04 · Sesión del usuario tal como la ve Domain. No lleva tokens: esos viven solo en Data (Keychain).
// C-01 · `nombre` viene de los datos de la cuenta (`full_name` del registro con correo o el nombre de Google).
// Es solo para mostrar (saludo); nunca decide permisos (domain-model.md §1).
// C-03 · `nombreDePila`, `apellidos` y `urlDeFoto` salen de los datos de la cuenta (Google) y sirven solo para la
// precarga del perfil (P-5), nunca para permisos.
// Espejo en Android: domain/.../cuentas/Sesion.kt.

public struct Sesion: Equatable, Sendable {
    public let usuarioId: String
    public let correo: String?
    public let nombre: String?
    public let nombreDePila: String?
    public let apellidos: String?
    public let urlDeFoto: String?

    public init(
        usuarioId: String,
        correo: String?,
        nombre: String? = nil,
        nombreDePila: String? = nil,
        apellidos: String? = nil,
        urlDeFoto: String? = nil
    ) {
        self.usuarioId = usuarioId
        self.correo = correo
        self.nombre = nombre
        self.nombreDePila = nombreDePila
        self.apellidos = apellidos
        self.urlDeFoto = urlDeFoto
    }
}
