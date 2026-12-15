// C-03 · El perfil en el servidor (CA-1, CA-5, CA-8, CA-9; ADR 0012). Espejo en Android: data/.../cuentas/RepositorioDePerfilSupabase.kt.
//
// - perfilPropio: `select` de `profiles` con sus `profile_types` del usuario de la sesión (RLS: `puede_ver_perfil`).
// - subirFoto: primero borra las fotos huérfanas de su carpeta (criterio del PO por H-2/H-10: el cupo de `avatars_alta`
//   es de 3 objetos y una foto huérfana nunca la usa el perfil, porque todavía no existe), y después sube el JPEG ya
//   procesado a `avatars/<uid>/<uuid>.jpg` con `upsert = false` (cada intento, un nombre nuevo).
// - crearPerfil: RPC `crear_perfil(p_nombre, p_apellidos, p_fecha_de_nacimiento, p_tipos, p_foto)`. Nunca envía el
//   usuario ni la liga: el servidor usa `auth.uid()`. `creado = false` si el perfil ya existía (CA-9).
//   C-05: la fecha de nacimiento va como «AAAA-MM-DD» (D-1); el servidor la valida otra vez (D-3, P-7).
// - registrarFechaDeNacimiento (C-05): RPC `registrar_fecha_de_nacimiento(p_fecha)` para perfiles sin fecha. Misma
//   fecha = sin cambio (idempotente); otra fecha ya guardada → `fecha_ya_registrada` (D-10).
// - borrarFoto: `remove` en `avatars` (la política `avatars_baja` nunca deja borrar la foto del perfil).
// - leer (LectorDeFotoDePerfil): descarga con la sesión, sin URL pública ni firmada (CA-6).
// Errores: sin red → sinConexion; sin sesión → sinSesion (sin tocar la red); RLS al crear (`perfiles_alta` exige el
// aviso vigente) → avisoNoAceptado; lo demás (incluidos `sin_tipos`, `foto_obligatoria`, `foto_invalida`, que Domain
// ya valida) → desconocido. C-05: `fecha_ya_registrada` → fechaYaRegistrada (otro dispositivo la guardó antes). Nada de esto escribe tokens ni datos del perfil en logs (AT-10).
import Foundation
import Auth
import PostgREST
import Storage
import Domain

public final class RepositorioDePerfilSupabase: RepositorioDePerfil, LectorDeFotoDePerfil, @unchecked Sendable {
    static let bucket = "avatars"

    private let auth: AuthClient?
    private let rest: PostgrestClient?
    private let storage: SupabaseStorageClient?
    private let nuevoNombre: @Sendable () -> String

    public convenience init(cliente: ClienteSupabase) {
        self.init(cliente: cliente, nuevoNombre: { UUID().uuidString.lowercased() })
    }

    init(cliente: ClienteSupabase, nuevoNombre: @escaping @Sendable () -> String) {
        self.auth = cliente.auth
        self.rest = cliente.rest
        self.storage = cliente.storage
        self.nuevoNombre = nuevoNombre
    }

    // MARK: - Filas del servidor

    private struct FilaDeTipo: Decodable { let type: String }

    private struct FilaDePerfil: Decodable {
        let id: String
        let firstName: String
        let lastName: String
        let photoPath: String?
        let birthDate: String?
        let profileTypes: [FilaDeTipo]?
        enum CodingKeys: String, CodingKey {
            case id, firstName = "first_name", lastName = "last_name", photoPath = "photo_path", birthDate = "birth_date",
                 profileTypes = "profile_types"
        }
    }

    private struct FilaDeCrearPerfil: Decodable {
        let id: String
        let firstName: String
        let lastName: String
        let photoPath: String?
        let birthDate: String?
        let tipos: [String]
        let creado: Bool
        enum CodingKeys: String, CodingKey {
            case id, firstName = "first_name", lastName = "last_name", photoPath = "photo_path", birthDate = "birth_date",
                 tipos, creado
        }
    }

    private struct ParametrosDeCrear: Encodable, Sendable {
        let nombre: String
        let apellidos: String
        let fechaDeNacimiento: String?
        let tipos: [String]
        let foto: String?
        enum CodingKeys: String, CodingKey {
            case nombre = "p_nombre", apellidos = "p_apellidos", fechaDeNacimiento = "p_fecha_de_nacimiento", tipos = "p_tipos",
                 foto = "p_foto"
        }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(nombre, forKey: .nombre)
            try c.encode(apellidos, forKey: .apellidos)
            try c.encode(fechaDeNacimiento, forKey: .fechaDeNacimiento) // `null` explícito: el servidor responde fecha_obligatoria
            try c.encode(tipos, forKey: .tipos)
            try c.encode(foto, forKey: .foto) // `null` explícito: Fan sin foto
        }
    }

    private struct ParametrosDeFecha: Encodable, Sendable {
        let fecha: String
        enum CodingKeys: String, CodingKey { case fecha = "p_fecha" }
    }

    // MARK: - RepositorioDePerfil

    public func perfilPropio() async throws -> Perfil? {
        let (rest, uid) = try conSesion(rest)
        do {
            let filas: [FilaDePerfil] = try await rest.from("profiles")
                .select("id,first_name,last_name,photo_path,birth_date,profile_types(type)")
                .eq("id", value: uid)
                .limit(1)
                .execute()
                .value
            return filas.first.map { fila in
                Perfil(usuarioId: fila.id.lowercased(), nombre: fila.firstName, apellidos: fila.lastName,
                       tipos: Self.tipos(fila.profileTypes?.map(\.type) ?? []), rutaDeFoto: fila.photoPath,
                       fechaDeNacimiento: fila.birthDate.flatMap(FechaCivil.desdeISO))
            }
        } catch {
            throw Self.traducir(error)
        }
    }

    public func subirFoto(_ foto: FotoProcesada) async throws -> String {
        let (storage, uid) = try conSesion(storage)
        await borrarFotosHuerfanas(storage.from(Self.bucket), uid: uid)
        let ruta = "\(uid)/\(nuevoNombre()).jpg"
        do {
            _ = try await storage.from(Self.bucket).upload(
                ruta,
                data: Data(foto.bytesJpeg),
                options: FileOptions(cacheControl: "3600", contentType: "image/jpeg", upsert: false)
            )
            return ruta
        } catch {
            throw Self.traducir(error)
        }
    }

    public func crearPerfil(_ datos: DatosDePerfilNormalizados, rutaDeFoto: String?) async throws -> PerfilGuardado {
        let (rest, _) = try conSesion(rest)
        // En el orden de los chips, para que el cuerpo sea estable.
        let tipos = TipoDePerfil.ordenParaMostrar.filter(datos.tipos.contains).map(\.rawValue)
        do {
            let filas: [FilaDeCrearPerfil] = try await rest
                .rpc("crear_perfil", params: ParametrosDeCrear(nombre: datos.nombre, apellidos: datos.apellidos,
                                                               fechaDeNacimiento: datos.fechaDeNacimiento?.description,
                                                               tipos: tipos, foto: rutaDeFoto))
                .execute()
                .value
            guard let fila = filas.first else { throw ErrorDePerfil.desconocido }
            let perfil = Perfil(usuarioId: fila.id.lowercased(), nombre: fila.firstName, apellidos: fila.lastName,
                                tipos: Self.tipos(fila.tipos), rutaDeFoto: fila.photoPath,
                                fechaDeNacimiento: fila.birthDate.flatMap(FechaCivil.desdeISO))
            return PerfilGuardado(perfil: perfil, creado: fila.creado)
        } catch {
            throw Self.traducir(error)
        }
    }

    public func registrarFechaDeNacimiento(_ fecha: FechaCivil) async throws {
        let (rest, _) = try conSesion(rest)
        do {
            try await rest.rpc("registrar_fecha_de_nacimiento", params: ParametrosDeFecha(fecha: fecha.description)).execute()
        } catch {
            throw Self.traducir(error)
        }
    }

    public func borrarFoto(ruta: String) async throws {
        let (storage, _) = try conSesion(storage)
        do {
            _ = try await storage.from(Self.bucket).remove(paths: [ruta])
        } catch {
            throw Self.traducir(error)
        }
    }

    // MARK: - LectorDeFotoDePerfil

    public func leer(ruta: String) async throws -> [UInt8] {
        let (storage, _) = try conSesion(storage)
        do {
            return [UInt8](try await storage.from(Self.bucket).download(path: ruta))
        } catch {
            throw Self.traducir(error)
        }
    }

    // MARK: - Apoyo

    /// Criterio del PO (H-2/H-10): antes de subir, borra las fotos de su carpeta. Se llama solo cuando todavía no hay
    /// perfil (Domain ya consultó `perfilPropio`), así que ninguna la usa el perfil; aun así, `avatars_baja` nunca deja
    /// borrar la del perfil. Si falla, la subida sigue: en el peor caso el cupo da error y se puede reintentar.
    private func borrarFotosHuerfanas(_ archivos: StorageFileApi, uid: String) async {
        guard let objetos = try? await archivos.list(path: uid) else { return }
        let rutas = objetos.map(\.name).filter { $0.hasSuffix(".jpg") }.map { "\(uid)/\($0)" }
        guard !rutas.isEmpty else { return }
        _ = try? await archivos.remove(paths: rutas)
    }

    /// Sin sesión no se llama a la red: la RPC y las políticas exigen `auth.uid()`.
    private func conSesion<Cliente>(_ cliente: Cliente?) throws -> (Cliente, String) {
        guard let cliente else { throw ErrorDePerfil.desconocido }
        guard let usuario = auth?.currentSession?.user else { throw ErrorDePerfil.sinSesion }
        return (cliente, usuario.id.uuidString.lowercased())
    }

    private static func tipos(_ crudos: [String]) -> Set<TipoDePerfil> {
        Set(crudos.compactMap(TipoDePerfil.init(rawValue:)))
    }

    static func traducir(_ error: Error) -> ErrorDePerfil {
        if let error = error as? ErrorDePerfil { return error }
        if let error = error as? URLError {
            return RepositorioDeSesionSupabase.esSinConexion(error) ? .sinConexion : .desconocido
        }
        if let error = error as? PostgrestError {
            // `perfiles_alta` exige el aviso vigente: sin él, RLS niega el alta del perfil.
            if error.message.contains("row-level security") { return .avisoNoAceptado }
            // C-05 · Otro dispositivo guardó otra fecha antes (D-10).
            if error.message.hasPrefix("fecha_ya_registrada") { return .fechaYaRegistrada }
            return .desconocido
        }
        if let error = error as? AuthError, case .sessionMissing = error { return .sinSesion }
        return .desconocido
    }
}
