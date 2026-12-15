import XCTest
import Auth
import Domain
@testable import Data

/// C-03 · RepositorioDePerfilSupabase sin red (ADR 0012): el HTTP lo responde un `fetch` falso.
/// Mismos casos que android/data/src/test/kotlin/mx/rugbyapp/data/cuentas/RepositorioDePerfilSupabaseTest.kt.
final class RepositorioDePerfilSupabaseTests: XCTestCase {
    private typealias R = RespuestasDePrueba
    private let uid = "8f2c0a4e-1b2d-4c3e-9f00-123456789abc"
    private let nombre = "0b5d9c1e-0000-4000-8000-000000000001"

    private func repositorioConSesion(_ servidor: ServidorFalsoDePrueba) async throws -> RepositorioDePerfilSupabase {
        servidor.responder = { _ in (200, R.sesion) }
        let cliente = ClienteSupabase(configuracion: R.configuracion, almacen: AlmacenEnMemoriaDePrueba(), fetch: servidor.fetch)
        _ = try await RepositorioDeSesionSupabase(cliente: cliente)
            .iniciarSesion(con: CredencialNativa(proveedor: .google, idToken: "id", accessToken: nil), nonce: "n")
        let nombre = nombre
        return RepositorioDePerfilSupabase(cliente: cliente, nuevoNombre: { nombre })
    }

    private func esperarError<T>(_ esperado: ErrorDePerfil, _ bloque: () async throws -> T,
                                 file: StaticString = #filePath, line: UInt = #line) async {
        do {
            _ = try await bloque()
            XCTFail("Se esperaba \(esperado)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? ErrorDePerfil, esperado, file: file, line: line)
        }
    }

    private func pedidosDespuesDelInicio(_ servidor: ServidorFalsoDePrueba) -> [URLRequest] {
        servidor.pedidos.filter { !($0.url?.path.hasPrefix("/auth/") ?? false) }
    }

    private let datos = DatosDePerfilNormalizados(nombre: "Daniela", apellidos: "Pérez López", tipos: [.padre, .jugador],
                                                  fechaDeNacimiento: FechaCivil(anio: 1990, mes: 5, dia: 10))

    // MARK: - perfilPropio

    func test_CP177c_perfilPropioLeeSuFilaConSusTiposYElTokenDelUsuario() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in
            (200, Data(#"[{"id":"8f2c0a4e-1b2d-4c3e-9f00-123456789abc","first_name":"Daniela","last_name":"Pérez","photo_path":"8f2c0a4e-1b2d-4c3e-9f00-123456789abc/x.jpg","birth_date":"1990-05-10","profile_types":[{"type":"jugador"},{"type":"padre"}]}]"#.utf8))
        }

        let perfil = try await repo.perfilPropio()

        XCTAssertEqual(perfil, Perfil(usuarioId: uid, nombre: "Daniela", apellidos: "Pérez", tipos: [.jugador, .padre],
                                      rutaDeFoto: "\(uid)/x.jpg", fechaDeNacimiento: FechaCivil(anio: 1990, mes: 5, dia: 10)))
        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.httpMethod, "GET")
        XCTAssertEqual(pedido.url?.path, "/rest/v1/profiles")
        XCTAssertEqual(R.query(pedido, "id"), "eq.\(uid)")
        XCTAssertEqual(R.query(pedido, "select"), "id,first_name,last_name,photo_path,birth_date,profile_types(type)")
        XCTAssertEqual(pedido.value(forHTTPHeaderField: "Authorization"), "Bearer at-123")
    }

    func test_CP177b_sinFilaNoHayPerfil() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (200, Data("[]".utf8)) }

        let perfil = try await repo.perfilPropio()

        XCTAssertNil(perfil)
    }

    // MARK: - crearPerfil

    func test_CP014_CP222b_crearPerfilLlamaALaRPCConLaFechaYSinUsuarioNiLiga() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in
            (200, Data(#"[{"id":"8f2c0a4e-1b2d-4c3e-9f00-123456789abc","first_name":"Daniela","last_name":"Pérez López","photo_path":"8f2c0a4e-1b2d-4c3e-9f00-123456789abc/f.jpg","birth_date":"1990-05-10","tipos":["jugador","padre"],"creado":true}]"#.utf8))
        }

        let guardado = try await repo.crearPerfil(datos, rutaDeFoto: "\(uid)/f.jpg")

        XCTAssertEqual(guardado, PerfilGuardado(perfil: Perfil(usuarioId: uid, nombre: "Daniela", apellidos: "Pérez López",
                                                               tipos: [.jugador, .padre], rutaDeFoto: "\(uid)/f.jpg",
                                                               fechaDeNacimiento: FechaCivil(anio: 1990, mes: 5, dia: 10)), creado: true))
        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.httpMethod, "POST")
        XCTAssertEqual(pedido.url?.path, "/rest/v1/rpc/crear_perfil")
        XCTAssertEqual(pedido.value(forHTTPHeaderField: "Authorization"), "Bearer at-123")
        let cuerpo = R.cuerpo(pedido)
        XCTAssertEqual(Set(cuerpo.keys), ["p_nombre", "p_apellidos", "p_fecha_de_nacimiento", "p_tipos", "p_foto"], "sin usuario ni liga")
        XCTAssertEqual(cuerpo["p_fecha_de_nacimiento"] as? String, "1990-05-10", "fecha civil AAAA-MM-DD (C-05, D-1)")
        XCTAssertEqual(cuerpo["p_tipos"] as? [String], ["jugador", "padre"])
        XCTAssertEqual(cuerpo["p_foto"] as? String, "\(uid)/f.jpg")
    }

    func test_CP014_soloFanSinFotoMandaFotoNula() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in
            (200, Data(#"[{"id":"8f2c0a4e-1b2d-4c3e-9f00-123456789abc","first_name":"Ana","last_name":"Ruiz","photo_path":null,"tipos":["fan"],"creado":true}]"#.utf8))
        }

        let guardado = try await repo.crearPerfil(DatosDePerfilNormalizados(nombre: "Ana", apellidos: "Ruiz", tipos: [.fan]), rutaDeFoto: nil)

        XCTAssertNil(guardado.perfil.rutaDeFoto)
        let cuerpo = R.cuerpo(try XCTUnwrap(servidor.pedidos.last))
        XCTAssertTrue(cuerpo["p_foto"] is NSNull, "p_foto va como null explícito")
    }

    func test_CP174b_siElPerfilYaExistiaLaRPCDevuelveCreadoFalse() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in
            (200, Data(#"[{"id":"8f2c0a4e-1b2d-4c3e-9f00-123456789abc","first_name":"Otro","last_name":"Dispositivo","photo_path":null,"tipos":["fan"],"creado":false}]"#.utf8))
        }

        let guardado = try await repo.crearPerfil(datos, rutaDeFoto: nil)

        XCTAssertFalse(guardado.creado)
        XCTAssertEqual(guardado.perfil.nombre, "Otro")
    }

    func test_CP175_sinAvisoVigenteRLSNiegaElAltaYEsAvisoNoAceptado() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in
            (403, Data(#"{"code":"42501","message":"new row violates row-level security policy for table \"profiles\"","details":null,"hint":null}"#.utf8))
        }

        await esperarError(.avisoNoAceptado) { try await repo.crearPerfil(self.datos, rutaDeFoto: nil) }
    }

    func test_CP173_erroresDeValidacionDelServidorSonDesconocido() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (400, Data(#"{"code":"22023","message":"foto_invalida","details":null,"hint":null}"#.utf8)) }

        await esperarError(.desconocido) { try await repo.crearPerfil(self.datos, rutaDeFoto: "x") }
    }

    // MARK: - Fecha de nacimiento (C-05)

    func test_CP222d_registrarFechaDeNacimientoLlamaALaRPCConLaFechaCivil() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (200, Data("true".utf8)) }

        try await repo.registrarFechaDeNacimiento(FechaCivil(anio: 2011, mes: 6, dia: 1))

        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.httpMethod, "POST")
        XCTAssertEqual(pedido.url?.path, "/rest/v1/rpc/registrar_fecha_de_nacimiento")
        XCTAssertEqual(R.cuerpo(pedido) as? [String: String], ["p_fecha": "2011-06-01"], "sin el usuario: auth.uid()")
    }

    func test_CP222d_otraFechaYaGuardadaEsFechaYaRegistradaYSinRedSinConexion() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (400, Data(#"{"code":"22023","message":"fecha_ya_registrada","details":null,"hint":null}"#.utf8)) }

        await esperarError(.fechaYaRegistrada) { try await repo.registrarFechaDeNacimiento(FechaCivil(anio: 2011, mes: 6, dia: 1)) }
        servidor.responder = { _ in throw URLError(.notConnectedToInternet) }
        await esperarError(.sinConexion) { try await repo.registrarFechaDeNacimiento(FechaCivil(anio: 2011, mes: 6, dia: 1)) }
    }

    func test_CP222c_unPerfilSinFechaSeLeeConFechaNula() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in
            (200, Data(#"[{"id":"8f2c0a4e-1b2d-4c3e-9f00-123456789abc","first_name":"Ana","last_name":"Ruiz","photo_path":null,"birth_date":null,"profile_types":[{"type":"fan"}]}]"#.utf8))
        }

        let perfil = try await repo.perfilPropio()

        XCTAssertNil(perfil?.fechaDeNacimiento)
    }

    // MARK: - Fotos

    func test_CP173g_antesDeSubirBorraLasFotosHuerfanasDeSuCarpetaYSubeConNombreNuevoSinUpsert() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { pedido in
            switch (pedido.httpMethod, pedido.url?.path) {
            case ("POST", "/storage/v1/object/list/avatars"):
                return (200, Data(#"[{"name":"vieja-1.jpg","id":"3f0e0000-0000-4000-8000-000000000001","updated_at":"2026-11-18T00:00:00Z","created_at":"2026-11-18T00:00:00Z","last_accessed_at":"2026-11-18T00:00:00Z","metadata":{"size":1024,"mimetype":"image/jpeg"}},{"name":"vieja-2.jpg","id":"3f0e0000-0000-4000-8000-000000000002","updated_at":"2026-11-18T00:00:00Z","created_at":"2026-11-18T00:00:00Z","last_accessed_at":"2026-11-18T00:00:00Z","metadata":{"size":1024,"mimetype":"image/jpeg"}},{"name":".emptyFolderPlaceholder","id":"3f0e0000-0000-4000-8000-000000000003","updated_at":"2026-11-18T00:00:00Z","created_at":"2026-11-18T00:00:00Z","last_accessed_at":"2026-11-18T00:00:00Z","metadata":{"size":1024,"mimetype":"image/jpeg"}}]"#.utf8))
            case ("DELETE", "/storage/v1/object/avatars"):
                return (200, Data(#"[{"name":"vieja-1.jpg"},{"name":"vieja-2.jpg"}]"#.utf8))
            default:
                return (200, Data(#"{"Key":"avatars/x","Id":"1"}"#.utf8))
            }
        }

        let ruta = try await repo.subirFoto(FotoProcesada(bytesJpeg: [0xFF, 0xD8, 0xFF, 0xD9]))

        XCTAssertEqual(ruta, "\(uid)/\(nombre).jpg")
        let pedidos = pedidosDespuesDelInicio(servidor)
        XCTAssertEqual(pedidos.map { "\($0.httpMethod ?? "") \($0.url?.path ?? "")" }, [
            "POST /storage/v1/object/list/avatars",
            "DELETE /storage/v1/object/avatars",
            "POST /storage/v1/object/avatars/\(uid)/\(nombre).jpg"
        ])
        XCTAssertEqual(R.cuerpo(pedidos[0])["prefix"] as? String, uid, "solo lista su carpeta")
        XCTAssertEqual(R.cuerpo(pedidos[1])["prefixes"] as? [String], ["\(uid)/vieja-1.jpg", "\(uid)/vieja-2.jpg"])
        let subida = pedidos[2]
        XCTAssertEqual(subida.value(forHTTPHeaderField: "x-upsert"), "false")
        XCTAssertEqual(subida.value(forHTTPHeaderField: "Authorization"), "Bearer at-123")
        XCTAssertEqual(subida.value(forHTTPHeaderField: "apikey"), "anon-de-prueba")
        let cuerpo = String(decoding: subida.httpBody ?? Data(), as: UTF8.self)
        XCTAssertTrue(cuerpo.contains("image/jpeg"), "se declara JPEG (el bucket solo acepta image/jpeg)")
    }

    func test_CP173g_sinHuerfanasNoBorraNadaYSiListarFallaSubeIgual() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { pedido in
            if pedido.url?.path == "/storage/v1/object/list/avatars" { return (500, Data(#"{"message":"x"}"#.utf8)) }
            return (200, Data(#"{"Key":"avatars/x","Id":"1"}"#.utf8))
        }

        _ = try await repo.subirFoto(FotoProcesada(bytesJpeg: [0xFF, 0xD8]))

        XCTAssertEqual(pedidosDespuesDelInicio(servidor).map(\.httpMethod), ["POST", "POST"], "lista (falla) y sube; no borra")
    }

    func test_CP173b_borrarFotoBorraSoloEsaRuta() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (200, Data("[]".utf8)) }

        try await repo.borrarFoto(ruta: "\(uid)/f.jpg")

        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.httpMethod, "DELETE")
        XCTAssertEqual(R.cuerpo(pedido)["prefixes"] as? [String], ["\(uid)/f.jpg"])
    }

    func test_CP178_laFotoDeMiPerfilSeDescargaConLaSesion() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (200, Data([0xFF, 0xD8, 0xFF])) }

        let bytes = try await repo.leer(ruta: "\(uid)/f.jpg")

        XCTAssertEqual(bytes, [0xFF, 0xD8, 0xFF])
        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.httpMethod, "GET")
        XCTAssertEqual(pedido.url?.path, "/storage/v1/object/avatars/\(uid)/f.jpg", "privado: nunca /object/public")
        XCTAssertEqual(pedido.value(forHTTPHeaderField: "Authorization"), "Bearer at-123")
    }

    // MARK: - Sin red y sin sesión

    func test_CP173e_sinRedEsSinConexion() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in throw URLError(.notConnectedToInternet) }

        await esperarError(.sinConexion) { try await repo.perfilPropio() }
        await esperarError(.sinConexion) { try await repo.crearPerfil(self.datos, rutaDeFoto: nil) }
        await esperarError(.sinConexion) { try await repo.subirFoto(FotoProcesada(bytesJpeg: [0xFF])) }
    }

    func test_sinSesionNoUsaLaRed() async {
        let servidor = ServidorFalsoDePrueba()
        let cliente = ClienteSupabase(configuracion: R.configuracion, almacen: AlmacenEnMemoriaDePrueba(), fetch: servidor.fetch)
        let repo = RepositorioDePerfilSupabase(cliente: cliente)

        await esperarError(.sinSesion) { try await repo.perfilPropio() }
        await esperarError(.sinSesion) { try await repo.crearPerfil(self.datos, rutaDeFoto: nil) }
        await esperarError(.sinSesion) { try await repo.subirFoto(FotoProcesada(bytesJpeg: [0xFF])) }
        await esperarError(.sinSesion) { try await repo.leer(ruta: "x/y.jpg") }
        XCTAssertTrue(servidor.pedidos.isEmpty)
    }
}

/// C-03 · La foto de la precarga solo se baja de Google por https (la URL sale de `user_metadata`, que escribe el cliente).
final class DescargadorDeFotoDeGoogleTests: XCTestCase {
    func test_CP171c_soloHttpsDeGoogleusercontent() {
        XCTAssertEqual(DescargadorDeFotoDeGoogle.urlPermitida("https://lh3.googleusercontent.com/a/ACg8=s96-c")?.absoluteString,
                       "https://lh3.googleusercontent.com/a/ACg8=s512-c", "pide 512 px en lugar de la miniatura")
        XCTAssertNotNil(DescargadorDeFotoDeGoogle.urlPermitida("https://lh3.googleusercontent.com/a/ACg8"))
        XCTAssertNil(DescargadorDeFotoDeGoogle.urlPermitida("http://lh3.googleusercontent.com/a/x"))
        XCTAssertNil(DescargadorDeFotoDeGoogle.urlPermitida("https://googleusercontent.com.malo.mx/a/x"))
        XCTAssertNil(DescargadorDeFotoDeGoogle.urlPermitida("https://malogoogleusercontent.com/a/x"))
        XCTAssertNil(DescargadorDeFotoDeGoogle.urlPermitida("https://usuario@lh3.googleusercontent.com/a/x"))
        XCTAssertNil(DescargadorDeFotoDeGoogle.urlPermitida("file:///etc/passwd"))
    }

    func test_CP171c_unaURLNoPermitidaNoTocaLaRed() async {
        let servidor = ServidorFalsoDePrueba()
        let descargador = DescargadorDeFotoDeGoogle(fetch: servidor.fetch)

        do {
            _ = try await descargador.descargar(url: "https://ejemplo.mx/foto.jpg")
            XCTFail("Se esperaba un error")
        } catch {
            XCTAssertEqual(error as? ErrorDePerfil, .fotoNoProcesable)
        }
        XCTAssertTrue(servidor.pedidos.isEmpty)
    }

    func test_CP171c_bajaLaFotoComoFotoOriginalYSinRedEsSinConexion() async throws {
        let servidor = ServidorFalsoDePrueba()
        servidor.responder = { _ in (200, Data([0xFF, 0xD8, 0xFF, 0xE0])) }
        let descargador = DescargadorDeFotoDeGoogle(fetch: servidor.fetch)

        let foto = try await descargador.descargar(url: "https://lh3.googleusercontent.com/a/x")

        XCTAssertEqual(foto.formato, .jpeg)
        XCTAssertNil(servidor.pedidos.last?.value(forHTTPHeaderField: "Authorization"), "sin la sesión de Supabase")
        servidor.responder = { _ in throw URLError(.notConnectedToInternet) }
        do {
            _ = try await descargador.descargar(url: "https://lh3.googleusercontent.com/a/x")
            XCTFail("Se esperaba sinConexion")
        } catch {
            XCTAssertEqual(error as? ErrorDePerfil, .sinConexion)
        }
    }
}

/// C-03 · P-2: la marca solo guarda el usuario y se borra al cerrar sesión (CP-177d-e).
final class AlmacenDeMarcaDePerfilTests: XCTestCase {
    func test_CP177d_guardaSoloElUsuarioYSeBorra() async throws {
        let suite = "marca-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let marca = AlmacenDeMarcaDePerfil(defaults: defaults)

        let antes = await marca.existe(usuarioId: "u-1")
        XCTAssertFalse(antes)
        await marca.guardar(usuarioId: "u-1")
        let deU1 = await marca.existe(usuarioId: "u-1")
        let deU2 = await marca.existe(usuarioId: "u-2")
        XCTAssertTrue(deU1)
        XCTAssertFalse(deU2, "la marca es de ese usuario")
        XCTAssertEqual(defaults.dictionaryRepresentation()[AlmacenDeMarcaDePerfil.clave] as? String, "u-1", "solo el id")
        await marca.borrar()
        let despues = await marca.existe(usuarioId: "u-1")
        XCTAssertFalse(despues)
    }
}
