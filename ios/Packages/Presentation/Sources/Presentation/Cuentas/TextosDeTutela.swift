import Foundation
import Domain

/// C-05 · Textos visibles de la tutela (§3.8, P-15). Son presentación, no reglas de negocio.
/// Espejo en Android: presentation/.../cuentas/TextosDeTutela.kt.
enum TextosDeTutela {
    static let porQueLaFecha = "La necesitamos para proteger a los menores de edad"
    static let sinConexionAlGuardarLaFecha = "No pudimos guardar tu fecha. Revisa tu conexión"
    static let menorSinTutor = "Funcionas como Fan hasta que tu mamá, papá o tutor se vincule y te autorice"
    static let compartelo = "Compártelo solo con tu hijo o hija"
    static let comparteloElMenor = "Compártelo solo con tu mamá, papá o tutor"

    static func vincular(esAdulto: Bool) -> String { esAdulto ? "Vincular a mi hijo" : "Vincular a mi tutor" }

    static func mensaje(de error: ErrorDeTutela) -> String {
        switch error {
        case .formatoInvalido: return "El código tiene 6 letras y números"
        case .codigoInvalido: return "Código inválido o vencido"
        case .demasiadosIntentos: return "Demasiados intentos. Espera una hora e inténtalo de nuevo"
        case .tutorSinAviso: return "Para vincularte, primero acepta el Aviso de Privacidad"
        case .limiteDeTutores: return "Este menor ya tiene 2 tutores"
        case .sinFechaDeNacimiento: return "Primero registra tu fecha de nacimiento"
        case .noEresTutor: return "Ya no eres tutor de esta persona"
        case .fotoCambio: return "La foto cambió. Revisa la nueva antes de aprobarla"
        case .menorDe13: return "Con esa fecha tendría menos de 13 años"
        case .sinConexion: return "No pudimos completar la vinculación. Revisa tu conexión"
        case .servidor: return "Algo salió mal. Inténtalo de nuevo"
        }
    }

    /// La fila de Mis vínculos (§3.8).
    static func descripcion(de vinculo: Vinculo) -> String {
        let nombre = vinculo.nombre.isEmpty ? "" : "\(vinculo.nombre) \(vinculo.apellidos)".trimmingCharacters(in: .whitespaces)
        switch (vinculo.rol, vinculo.estado) {
        case (.soyTutor, .faltaAutorizacion): return "\(nombre) · Falta tu autorización"
        case (.soyTutor, .autorizado), (.soyMenor, .autorizado): return "\(nombre) · Autorizado"
        case (.soyTutor, .terminado):
            // El servidor ya no muestra su nombre al ex tutor (D-9).
            return nombre.isEmpty ? "Cumplió 18 años y ya administra su cuenta" : "\(nombre) cumplió 18 años y ya administra su cuenta"
        case (.soyMenor, .faltaAutorizacion): return "Esperando la autorización de \(nombre)"
        case (.soyMenor, .terminado): return "Ya administras tu cuenta"
        }
    }

    static func estado(_ estado: EstadoDelVinculo) -> String {
        switch estado {
        case .faltaAutorizacion: return "Falta tu autorización"
        case .autorizado: return "Autorizado"
        case .terminado: return "Ya administra su cuenta"
        }
    }

    static func edad(_ anios: Int) -> String { anios == 1 ? "1 año" : "\(anios) años" }

    /// «Vence el 16 de diciembre, 12:30 p.m.» en la zona del teléfono.
    static func vence(_ fecha: Date, zona: TimeZone) -> String {
        let formato = DateFormatter()
        formato.locale = Locale(identifier: "es_MX")
        formato.timeZone = zona
        formato.setLocalizedDateFormatFromTemplate("d MMMM h:mm a")
        return "Vence el \(formato.string(from: fecha))"
    }
}
