// SP-04 · Configuración y construcción del cliente de Supabase. Solo la llave anon/publishable (AT-16, CLAUDE.md).
// Sin configuración no se crea el cliente: los repositorios responden `configuracionIncompleta` y la app arranca igual.
// C-01 · Un solo cliente por app (ADR 0006): el mismo `AuthClient` (sesión y `code_verifier` de PKCE en el mismo
// almacén) y un `PostgrestClient` que manda el access token de ESE `AuthClient`. Lo comparten los repositorios de
// sesión, registro y consentimiento. C-02 · también recuperación.
// C-03 · Y un `SupabaseStorageClient` (bucket privado `avatars`, ADR 0012) que también manda el access token de ese
// mismo `AuthClient` en cada pedido: las fotos se suben, se borran y se descargan con la sesión, nunca con URL pública.
// Espejo en Android: data/.../cuentas/ClienteSupabase.kt.
import Foundation
import Auth
import PostgREST
import Storage

public struct ConfiguracionDeSupabase: Equatable, Sendable {
    public let url: String
    public let anonKey: String

    public init(url: String, anonKey: String) {
        self.url = url.trimmingCharacters(in: .whitespacesAndNewlines)
        self.anonKey = anonKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// URL base del proyecto (https) o `nil` si la configuración está incompleta.
    var urlBase: URL? {
        guard !anonKey.isEmpty, let url = URL(string: url), url.scheme == "https", url.host?.isEmpty == false else { return nil }
        return url
    }

    var urlDeAuth: URL? { urlBase?.appendingPathComponent("auth/v1") }
    var urlDeRest: URL? { urlBase?.appendingPathComponent("rest/v1") }
    var urlDeStorage: URL? { urlBase?.appendingPathComponent("storage/v1") }
}

/// Cliente compartido. Se crea una vez en la raíz de composición y se pasa a cada repositorio.
public final class ClienteSupabase: Sendable {
    typealias Fetch = AuthClient.FetchHandler

    /// Adonde vuelve el enlace de verificación del correo (ADR 0008). Debe estar en Redirect URLs de Supabase.
    static let urlDeRegreso = URL(string: "rugbyapp://auth-callback")!
    /// C-02 · Adonde vuelve el enlace de recuperación de contraseña (ADR 0008). También en Redirect URLs, exacta.
    static let urlDeRecuperacion = URL(string: "rugbyapp://recuperar-contrasena")!

    /// C-02 · `rugbyapp://auth-callback` con path vacío (cierra C-01 H-1): `…/auth-callback/x?code=…` no es enlace.
    public static func esEnlaceDeVerificacion(_ url: URL) -> Bool { coincide(url, con: urlDeRegreso) }

    /// C-02 · `rugbyapp://recuperar-contrasena` con path vacío. Nunca se canjea como verificación, ni al revés (C02-7).
    public static func esEnlaceDeRecuperacion(_ url: URL) -> Bool { coincide(url, con: urlDeRecuperacion) }

    private static func coincide(_ url: URL, con esperada: URL) -> Bool {
        url.scheme?.lowercased() == esperada.scheme && url.host?.lowercased() == esperada.host && url.path.isEmpty
    }

    let configuracion: ConfiguracionDeSupabase
    let almacen: any AlmacenSeguroDeSesion
    let fetch: Fetch
    let auth: AuthClient?
    let rest: PostgrestClient?
    /// C-03 · Storage con el token del mismo `AuthClient`.
    let storage: SupabaseStorageClient?

    public convenience init(configuracion: ConfiguracionDeSupabase, almacen: any AlmacenSeguroDeSesion) {
        self.init(configuracion: configuracion, almacen: almacen, fetch: { try await URLSession.shared.data(for: $0) })
    }

    init(configuracion: ConfiguracionDeSupabase, almacen: any AlmacenSeguroDeSesion, fetch: @escaping Fetch) {
        self.configuracion = configuracion
        self.almacen = almacen
        self.fetch = fetch
        let auth = Self.crearAuth(configuracion: configuracion, almacen: almacen, fetch: fetch)
        self.auth = auth
        self.rest = auth.flatMap { Self.crearRest(configuracion: configuracion, auth: $0, fetch: fetch) }
        self.storage = auth.flatMap { Self.crearStorage(configuracion: configuracion, auth: $0, fetch: fetch) }
    }

    static func crearAuth(configuracion: ConfiguracionDeSupabase, almacen: any AuthLocalStorage, fetch: @escaping Fetch) -> AuthClient? {
        guard let url = configuracion.urlDeAuth else { return nil }
        return AuthClient(
            url: url,
            headers: ["apikey": configuracion.anonKey],
            flowType: .pkce,
            redirectToURL: urlDeRegreso,
            localStorage: almacen,
            logger: nil, // AT-10: sin logs del SDK (pueden incluir tokens)
            fetch: fetch,
            emitLocalSessionAsInitialSession: true
        )
    }

    /// PostgREST con la llave anon en `apikey` y el access token del usuario en `Authorization`, tomado en cada
    /// pedido del mismo `AuthClient` (lo renueva si venció). Sin sesión, el pedido falla con `sessionMissing`.
    static func crearRest(configuracion: ConfiguracionDeSupabase, auth: AuthClient, fetch: @escaping Fetch) -> PostgrestClient? {
        guard let url = configuracion.urlDeRest else { return nil }
        return PostgrestClient(
            url: url,
            headers: ["apikey": configuracion.anonKey],
            logger: nil,
            fetch: { pedido in
                var conToken = pedido
                let token = try await auth.session.accessToken
                conToken.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                return try await fetch(conToken)
            },
            // Sin reintentos automáticos: el error llega enseguida a la UI, que ofrece reintentar (la RPC es idempotente).
            retryEnabled: false
        )
    }

    /// C-03 · Storage con la llave anon en `apikey` y el access token del usuario en `Authorization`, tomado en cada
    /// pedido del mismo `AuthClient` (como `rest`). Sin sesión, el pedido falla con `sessionMissing`. Sin logs (AT-10).
    static func crearStorage(configuracion: ConfiguracionDeSupabase, auth: AuthClient, fetch: @escaping Fetch) -> SupabaseStorageClient? {
        guard let url = configuracion.urlDeStorage else { return nil }
        let conToken: @Sendable (URLRequest) async throws -> URLRequest = { pedido in
            var conToken = pedido
            let token = try await auth.session.accessToken
            conToken.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            return conToken
        }
        return SupabaseStorageClient(configuration: StorageClientConfiguration(
            url: url,
            headers: ["apikey": configuracion.anonKey],
            session: StorageHTTPSession(
                fetch: { try await fetch(conToken($0)) },
                upload: { pedido, datos in
                    var conCuerpo = try await conToken(pedido)
                    conCuerpo.httpBody = datos
                    return try await fetch(conCuerpo)
                }
            ),
            logger: nil
        ))
    }
}
