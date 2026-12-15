// C-03 · Baja la foto de Google para la precarga (CA-4, P-5). La URL sale de `user_metadata`, que el cliente puede
// escribir, así que solo se baja si es `https` y el host es `googleusercontent.com` o uno de sus subdominios; si no,
// se descarta sin tocar la red. Pide 512 px (`=s512-c`) en lugar de la miniatura de 96 px. La entrega como
// `FotoOriginal` para que pase por el mismo procesado (recorte, 512 px, JPEG sin metadatos). Sin cookies ni sesión de
// Supabase: es una petición anónima a Google. Espejo en Android: data/.../cuentas/DescargadorDeFotoDeGoogle.kt.
import Foundation
import Domain

public struct DescargadorDeFotoDeGoogle: DescargadorDeFotoDePrecarga {
    typealias Fetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    private let fetch: Fetch

    public init() {
        let sesion = URLSession(configuration: .ephemeral)
        self.init(fetch: { try await sesion.data(for: $0) })
    }

    init(fetch: @escaping Fetch) {
        self.fetch = fetch
    }

    public func descargar(url: String) async throws -> FotoOriginal {
        guard let destino = Self.urlPermitida(url) else { throw ErrorDePerfil.fotoNoProcesable }
        let datos: Data
        let respuesta: URLResponse
        do {
            (datos, respuesta) = try await fetch(URLRequest(url: destino, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
        } catch let error as URLError {
            throw RepositorioDeSesionSupabase.esSinConexion(error) ? ErrorDePerfil.sinConexion : ErrorDePerfil.desconocido
        }
        guard let http = respuesta as? HTTPURLResponse, (200..<300).contains(http.statusCode), !datos.isEmpty else {
            throw ErrorDePerfil.desconocido
        }
        return FotoOriginal(bytes: [UInt8](datos))
    }

    /// `https` y host `googleusercontent.com` (o subdominio). Cambia el tamaño `=sNN-c` por `=s512-c`.
    static func urlPermitida(_ texto: String) -> URL? {
        guard var componentes = URLComponents(string: texto), componentes.scheme?.lowercased() == "https",
              let host = componentes.host?.lowercased(),
              host == "googleusercontent.com" || host.hasSuffix(".googleusercontent.com"),
              componentes.user == nil, componentes.password == nil, componentes.port == nil
        else { return nil }
        if let rango = componentes.path.range(of: #"=s\d+(-c)?$"#, options: .regularExpression) {
            componentes.path.replaceSubrange(rango, with: "=s512-c")
        }
        return componentes.url
    }
}
