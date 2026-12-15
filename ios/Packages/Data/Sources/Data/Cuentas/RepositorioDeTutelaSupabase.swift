// C-05 · La tutela en el servidor (ADR 0015). Espejo en Android: data/.../cuentas/RepositorioDeTutelaSupabase.kt.
//
// - generarCodigo: RPC `generar_codigo_de_vinculo()` → (code, expires_at). El servidor decide el código y su vencimiento.
// - vincular: RPC `vincular_con_codigo(p_codigo)` → (resultado, otra_persona). Los resultados de negocio llegan como
//   valor, no como error (así el servidor guarda el intento fallido, P-11). Para devolver el vínculo con su nombre y
//   estado se lee `mis_vinculos()` justo después.
// - autorizar: RPC `autorizar_menor(p_menor, p_version)` → `false` si ya estaba (idempotente, D-11).
// - misVinculos: RPC `mis_vinculos()`; nada se guarda en el dispositivo (D-12).
// - corregirFecha: RPC `corregir_fecha_de_nacimiento_del_menor(p_menor, p_fecha)` (D-10).
// - rutaDeFotoDelMenor: `profiles.photo_path` del menor con la RLS de siempre (el tutor vigente lo ve; H-1).
// - aprobarFoto: RPC `aprobar_foto_del_menor(p_menor, p_ruta)` con la ruta que vio el tutor (D-6, P-4, H-1).
// Nunca envía el usuario de la sesión: el servidor usa `auth.uid()`. Errores: sin red → sinConexion (no llegó al
// servidor, no gasta intentos); los mensajes del servidor se traducen por su prefijo (ADR 0009); lo demás → servidor.
import Foundation
import Auth
import PostgREST
import Domain

public final class RepositorioDeTutelaSupabase: RepositorioDeTutela, @unchecked Sendable {
    private let auth: AuthClient?
    private let rest: PostgrestClient?

    public init(cliente: ClienteSupabase) {
        self.auth = cliente.auth
        self.rest = cliente.rest
    }

    // MARK: - Filas y parámetros

    private struct FilaDeCodigo: Decodable {
        let code: String
        let expiresAt: String
        enum CodingKeys: String, CodingKey { case code, expiresAt = "expires_at" }
    }

    private struct FilaDeVincular: Decodable {
        let resultado: String
        let otraPersona: String?
        enum CodingKeys: String, CodingKey { case resultado, otraPersona = "otra_persona" }
    }

    private struct FilaDeVinculo: Decodable {
        let otraPersona: String
        let nombre: String?
        let apellidos: String?
        let fechaDeNacimiento: String?
        let rol: String
        let estado: String
        enum CodingKeys: String, CodingKey {
            case otraPersona = "otra_persona", nombre, apellidos, fechaDeNacimiento = "fecha_de_nacimiento", rol, estado
        }
    }

    private struct ParametrosDeCodigo: Encodable, Sendable {
        let codigo: String
        enum CodingKeys: String, CodingKey { case codigo = "p_codigo" }
    }

    private struct ParametrosDeAutorizar: Encodable, Sendable {
        let menor: String
        let version: String
        enum CodingKeys: String, CodingKey { case menor = "p_menor", version = "p_version" }
    }

    private struct ParametrosDeCorregir: Encodable, Sendable {
        let menor: String
        let fecha: String
        enum CodingKeys: String, CodingKey { case menor = "p_menor", fecha = "p_fecha" }
    }

    private struct ParametrosDeFoto: Encodable, Sendable {
        let menor: String
        let ruta: String
        enum CodingKeys: String, CodingKey { case menor = "p_menor", ruta = "p_ruta" }
    }

    private struct FilaDeFoto: Decodable {
        let photoPath: String?
        enum CodingKeys: String, CodingKey { case photoPath = "photo_path" }
    }

    // MARK: - RepositorioDeTutela

    public func generarCodigo() async throws -> CodigoGenerado {
        let rest = try restConSesion()
        do {
            let filas: [FilaDeCodigo] = try await rest.rpc("generar_codigo_de_vinculo").execute().value
            guard let fila = filas.first, let vence = Self.instante(fila.expiresAt) else { throw ErrorDeTutela.servidor }
            return CodigoGenerado(codigo: try CodigoDeVinculo.desde(fila.code), vence: vence)
        } catch let error as ErrorDeTutela {
            throw error == .formatoInvalido ? .servidor : error
        } catch {
            throw Self.traducir(error)
        }
    }

    public func vincular(_ codigo: CodigoDeVinculo) async throws -> ResultadoDeVincular {
        let rest = try restConSesion()
        let fila: FilaDeVincular
        do {
            let filas: [FilaDeVincular] = try await rest.rpc("vincular_con_codigo", params: ParametrosDeCodigo(codigo: codigo.valor))
                .execute().value
            guard let primera = filas.first else { throw ErrorDeTutela.servidor }
            fila = primera
        } catch {
            throw Self.traducir(error)
        }
        let yaEstaban: Bool
        switch fila.resultado {
        case "vinculados": yaEstaban = false
        case "ya_vinculados": yaEstaban = true
        case "codigo_invalido": throw ErrorDeTutela.codigoInvalido
        case "demasiados_intentos": throw ErrorDeTutela.demasiadosIntentos
        case "tutor_sin_aviso": throw ErrorDeTutela.tutorSinAviso
        case "limite_de_tutores": throw ErrorDeTutela.limiteDeTutores
        case "sin_fecha": throw ErrorDeTutela.sinFechaDeNacimiento
        default: throw ErrorDeTutela.servidor
        }
        guard let otra = fila.otraPersona?.lowercased() else { throw ErrorDeTutela.servidor }
        // El vínculo ya quedó en el servidor: si la lectura falla, se devuelve sin nombre (Mis vínculos lo completa).
        let vinculo = (try? await misVinculos())?.first { $0.otraPersonaId == otra }
            ?? Vinculo(otraPersonaId: otra, nombre: "", apellidos: "", rol: .soyTutor, estado: .faltaAutorizacion)
        return yaEstaban ? .yaVinculados(vinculo) : .vinculados(vinculo)
    }

    public func autorizar(menorId: String, versionDelAviso: String) async throws -> Bool {
        let rest = try restConSesion()
        do {
            let nueva: Bool = try await rest.rpc("autorizar_menor", params: ParametrosDeAutorizar(menor: menorId, version: versionDelAviso))
                .execute().value
            return nueva
        } catch {
            throw Self.traducir(error)
        }
    }

    public func misVinculos() async throws -> [Vinculo] {
        let rest = try restConSesion()
        do {
            let filas: [FilaDeVinculo] = try await rest.rpc("mis_vinculos").execute().value
            return filas.compactMap(Self.vinculo)
        } catch {
            throw Self.traducir(error)
        }
    }

    public func corregirFecha(menorId: String, fecha: FechaCivil) async throws {
        let rest = try restConSesion()
        do {
            try await rest.rpc("corregir_fecha_de_nacimiento_del_menor",
                               params: ParametrosDeCorregir(menor: menorId, fecha: fecha.description)).execute()
        } catch {
            throw Self.traducir(error)
        }
    }

    public func rutaDeFotoDelMenor(menorId: String) async throws -> String? {
        let rest = try restConSesion()
        do {
            let filas: [FilaDeFoto] = try await rest.from("profiles").select("photo_path").eq("id", value: menorId).limit(1)
                .execute().value
            return filas.first?.photoPath
        } catch {
            throw Self.traducir(error)
        }
    }

    public func aprobarFoto(menorId: String, ruta: String) async throws {
        let rest = try restConSesion()
        do {
            try await rest.rpc("aprobar_foto_del_menor", params: ParametrosDeFoto(menor: menorId, ruta: ruta)).execute()
        } catch {
            throw Self.traducir(error)
        }
    }

    // MARK: - Apoyo

    /// Sin sesión no se llama a la red: todas las RPC exigen `auth.uid()`.
    private func restConSesion() throws -> PostgrestClient {
        guard let auth, let rest, auth.currentSession != nil else { throw ErrorDeTutela.servidor }
        return rest
    }

    private static func vinculo(_ fila: FilaDeVinculo) -> Vinculo? {
        let rol: RolEnVinculo
        switch fila.rol {
        case "tutor": rol = .soyTutor
        case "menor": rol = .soyMenor
        default: return nil
        }
        let estado: EstadoDelVinculo
        switch fila.estado {
        case "autorizado": estado = .autorizado
        case "falta_autorizacion": estado = .faltaAutorizacion
        case "terminado": estado = .terminado
        default: return nil
        }
        return Vinculo(otraPersonaId: fila.otraPersona.lowercased(), nombre: fila.nombre ?? "", apellidos: fila.apellidos ?? "",
                       rol: rol, estado: estado, fechaDeNacimiento: fila.fechaDeNacimiento.flatMap(FechaCivil.desdeISO))
    }

    /// `timestamptz` de PostgREST («2026-12-16T18:30:00.123456+00:00»), con o sin fracción de segundo.
    static func instante(_ texto: String) -> Date? {
        let conFraccion = ISO8601DateFormatter()
        conFraccion.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let fecha = conFraccion.date(from: texto) { return fecha }
        let sinFraccion = ISO8601DateFormatter()
        sinFraccion.formatOptions = [.withInternetDateTime]
        return sinFraccion.date(from: texto)
    }

    static func traducir(_ error: Error) -> ErrorDeTutela {
        if let error = error as? ErrorDeTutela { return error }
        if let error = error as? URLError {
            return RepositorioDeSesionSupabase.esSinConexion(error) ? .sinConexion : .servidor
        }
        if let error = error as? PostgrestError {
            let mensaje = error.message
            if mensaje.hasPrefix("no_eres_tutor") { return .noEresTutor }
            if mensaje.hasPrefix("menor_de_13") { return .menorDe13 }
            if mensaje.hasPrefix("sin_fecha") { return .sinFechaDeNacimiento }
            if mensaje.hasPrefix("foto_cambio") { return .fotoCambio }
            return .servidor
        }
        return .servidor
    }
}
