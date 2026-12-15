// C-05 · Un vínculo de tutela visto desde la cuenta de la sesión (domain-model.md §1, «Tutela» y «Fin de la tutela»).
// Espejo en Android: domain/.../cuentas/Vinculo.kt.

/// Mi papel en el vínculo.
public enum RolEnVinculo: Equatable, Sendable {
    case soyTutor
    case soyMenor
}

public enum EstadoDelVinculo: Equatable, Sendable {
    /// Vinculados, pero el tutor no ha aceptado el aviso en nombre del menor (D-11).
    case faltaAutorizacion
    case autorizado
    /// El menor cumplió 18 (D-9): el tutor ya no ve sus datos.
    case terminado
}

public struct Vinculo: Equatable, Sendable {
    public let otraPersonaId: String
    /// Vacíos si el servidor ya no deja verlos (el menor cumplió 18).
    public let nombre: String
    public let apellidos: String
    public let rol: RolEnVinculo
    public let estado: EstadoDelVinculo
    /// La del menor, solo cuando soy su tutor vigente (para mostrar su edad); `nil` en los demás casos.
    public let fechaDeNacimiento: FechaCivil?

    public init(otraPersonaId: String, nombre: String, apellidos: String, rol: RolEnVinculo, estado: EstadoDelVinculo,
                fechaDeNacimiento: FechaCivil? = nil) {
        self.otraPersonaId = otraPersonaId
        self.nombre = nombre
        self.apellidos = apellidos
        self.rol = rol
        self.estado = estado
        self.fechaDeNacimiento = fechaDeNacimiento
    }
}
