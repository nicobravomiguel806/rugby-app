import XCTest
import Auth
import Domain
@testable import Data

/// C-05 · RepositorioDeTutelaSupabase y RelojCivilDelSistema sin red (ADR 0015): el HTTP lo responde un `fetch` falso.
/// Mismos casos que android/data/src/test/kotlin/mx/rugbyapp/data/cuentas/RepositorioDeTutelaSupabaseTest.kt.
final class RepositorioDeTutelaSupabaseTests: XCTestCase {
    private typealias R = RespuestasDePrueba
    private let menor = "0c5d0000-0000-4000-8000-000000000102"

    private func repositorioConSesion(_ servidor: ServidorFalsoDePrueba) async throws -> RepositorioDeTutelaSupabase {
        servidor.responder = { _ in (200, R.sesion) }
        let cliente = ClienteSupabase(configuracion: R.configuracion, almacen: AlmacenEnMemoriaDePrueba(), fetch: servidor.fetch)
        _ = try await RepositorioDeSesionSupabase(cliente: cliente)
            .iniciarSesion(con: CredencialNativa(proveedor: .google, idToken: "id", accessToken: nil), nonce: "n")
        return RepositorioDeTutelaSupabase(cliente: cliente)
    }

    private func esperarError<T>(_ esperado: ErrorDeTutela, _ bloque: () async throws -> T,
                                 file: StaticString = #filePath, line: UInt = #line) async {
        do {
            _ = try await bloque()
            XCTFail("Se esperaba \(esperado)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? ErrorDeTutela, esperado, file: file, line: line)
        }
    }

    private func codigo(_ texto: String = "ABC234") throws -> CodigoDeVinculo { try CodigoDeVinculo.desde(texto) }

    private var vinculosJSON: Data {
        Data("""
        [{"otra_persona":"0C5D0000-0000-4000-8000-000000000102","nombre":"Mateo","apellidos":"Ruiz","fecha_de_nacimiento":"2011-06-01","rol":"tutor","estado":"falta_autorizacion"},
         {"otra_persona":"0c5d0000-0000-4000-8000-000000000114","nombre":null,"apellidos":null,"fecha_de_nacimiento":null,"rol":"tutor","estado":"terminado"},
         {"otra_persona":"0c5d0000-0000-4000-8000-000000000101","nombre":"Laura","apellidos":"Pérez","fecha_de_nacimiento":null,"rol":"menor","estado":"autorizado"}]
        """.utf8)
    }

    // MARK: - Generar código (CP-224)

    func test_CP224b_generarCodigoLlamaALaRPCSinParametrosYLeeElVencimientoDelServidor() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (200, Data(#"[{"code":"K7M2QX","expires_at":"2026-12-16T18:30:00.123456+00:00"}]"#.utf8)) }

        let generado = try await repo.generarCodigo()

        XCTAssertEqual(generado.codigo.valor, "K7M2QX")
        XCTAssertEqual(generado.vence.timeIntervalSince1970, 1_797_445_800.123456, accuracy: 0.001)
        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.httpMethod, "POST")
        XCTAssertEqual(pedido.url?.path, "/rest/v1/rpc/generar_codigo_de_vinculo")
        XCTAssertEqual(pedido.value(forHTTPHeaderField: "Authorization"), "Bearer at-123")
        XCTAssertTrue(R.cuerpo(pedido).isEmpty, "el servidor usa auth.uid(): no se manda el usuario")
    }

    func test_CP224b_unVencimientoSinFraccionTambienSeLee() {
        XCTAssertEqual(RepositorioDeTutelaSupabase.instante("2026-12-16T18:30:00+00:00")?.timeIntervalSince1970, 1_797_445_800)
        XCTAssertNil(RepositorioDeTutelaSupabase.instante("mañana"))
    }

    // MARK: - Vincular (CP-225, CP-226, CP-233)

    func test_CP225a_vincularMandaElCodigoNormalizadoYDevuelveElVinculoDeMisVinculos() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        let vinculos = vinculosJSON
        servidor.responder = { pedido in
            pedido.url?.path == "/rest/v1/rpc/vincular_con_codigo"
                ? (200, Data(#"[{"resultado":"vinculados","otra_persona":"0c5d0000-0000-4000-8000-000000000102"}]"#.utf8))
                : (200, vinculos)
        }

        let resultado = try await repo.vincular(codigo())

        XCTAssertEqual(resultado, .vinculados(Vinculo(otraPersonaId: menor, nombre: "Mateo", apellidos: "Ruiz", rol: .soyTutor,
                                                      estado: .faltaAutorizacion,
                                                      fechaDeNacimiento: FechaCivil(anio: 2011, mes: 6, dia: 1))))
        let pedidos = servidor.pedidos.filter { $0.url?.path.hasPrefix("/rest/") ?? false }
        XCTAssertEqual(pedidos.map { $0.url?.path }, ["/rest/v1/rpc/vincular_con_codigo", "/rest/v1/rpc/mis_vinculos"])
        XCTAssertEqual(R.cuerpo(pedidos[0]) as? [String: String], ["p_codigo": "ABC234"])
    }

    func test_CP233c_yaVinculadosEsExitoYSiMisVinculosFallaDevuelveElVinculoSinNombre() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { pedido in
            if pedido.url?.path == "/rest/v1/rpc/mis_vinculos" { throw URLError(.networkConnectionLost) }
            return (200, Data(#"[{"resultado":"ya_vinculados","otra_persona":"0c5d0000-0000-4000-8000-000000000102"}]"#.utf8))
        }

        let resultado = try await repo.vincular(codigo())

        guard case .yaVinculados(let vinculo) = resultado else { return XCTFail("Se esperaba yaVinculados") }
        XCTAssertEqual(vinculo.otraPersonaId, menor)
        XCTAssertEqual(vinculo.nombre, "")
    }

    func test_CP225_losResultadosDelServidorSeTraducenAErroresDeTutela() async throws {
        let casos: [(String, ErrorDeTutela)] = [
            ("codigo_invalido", .codigoInvalido), ("demasiados_intentos", .demasiadosIntentos),
            ("tutor_sin_aviso", .tutorSinAviso), ("limite_de_tutores", .limiteDeTutores),
            ("sin_fecha", .sinFechaDeNacimiento), ("algo_nuevo", .servidor)
        ]
        for (resultado, esperado) in casos {
            let servidor = ServidorFalsoDePrueba()
            let repo = try await repositorioConSesion(servidor)
            servidor.responder = { _ in (200, Data(#"[{"resultado":"\#(resultado)","otra_persona":null}]"#.utf8)) }

            await esperarError(esperado) { try await repo.vincular(self.codigo()) }
            XCTAssertEqual(servidor.pedidos.filter { $0.url?.path == "/rest/v1/rpc/mis_vinculos" }.count, 0, resultado)
        }
    }

    // MARK: - Autorizar (CP-227) y mis vínculos (CP-017, CP-229)

    func test_CP227_autorizarMandaMenorYVersionYDevuelveSiEraNueva() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (200, Data("false".utf8)) }

        let nueva = try await repo.autorizar(menorId: menor, versionDelAviso: "v0-borrador")

        XCTAssertFalse(nueva, "false = ya estaba (idempotente)")
        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.url?.path, "/rest/v1/rpc/autorizar_menor")
        XCTAssertEqual(R.cuerpo(pedido) as? [String: String], ["p_menor": menor, "p_version": "v0-borrador"])
    }

    func test_CP227a_unNoTutorRecibeNoEresTutor() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (403, Data(#"{"code":"42501","message":"no_eres_tutor","details":null,"hint":null}"#.utf8)) }

        await esperarError(.noEresTutor) { try await repo.autorizar(menorId: self.menor, versionDelAviso: "v0-borrador") }
        await esperarError(.noEresTutor) { try await repo.aprobarFoto(menorId: self.menor, ruta: "\(self.menor)/a.jpg") }
    }

    func test_CP017_misVinculosTraduceRolEstadoYFecha() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        let vinculos = vinculosJSON
        servidor.responder = { _ in (200, vinculos) }

        let lista = try await repo.misVinculos()

        XCTAssertEqual(lista, [
            Vinculo(otraPersonaId: menor, nombre: "Mateo", apellidos: "Ruiz", rol: .soyTutor, estado: .faltaAutorizacion,
                    fechaDeNacimiento: FechaCivil(anio: 2011, mes: 6, dia: 1)),
            Vinculo(otraPersonaId: "0c5d0000-0000-4000-8000-000000000114", nombre: "", apellidos: "", rol: .soyTutor, estado: .terminado),
            Vinculo(otraPersonaId: "0c5d0000-0000-4000-8000-000000000101", nombre: "Laura", apellidos: "Pérez", rol: .soyMenor,
                    estado: .autorizado)
        ])
        XCTAssertEqual(servidor.pedidos.last?.url?.path, "/rest/v1/rpc/mis_vinculos")
    }

    // MARK: - Corregir fecha (CP-231) y foto (CP-232)

    func test_CP231_corregirFechaMandaLaFechaCivilYTraduceMenorDe13() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (204, Data()) }

        try await repo.corregirFecha(menorId: menor, fecha: FechaCivil(anio: 2010, mes: 3, dia: 9))

        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.url?.path, "/rest/v1/rpc/corregir_fecha_de_nacimiento_del_menor")
        XCTAssertEqual(R.cuerpo(pedido) as? [String: String], ["p_menor": menor, "p_fecha": "2010-03-09"])
        servidor.responder = { _ in (400, Data(#"{"code":"22023","message":"menor_de_13","details":null,"hint":null}"#.utf8)) }
        await esperarError(.menorDe13) { try await repo.corregirFecha(menorId: self.menor, fecha: FechaCivil(anio: 2020, mes: 1, dia: 1)) }
    }

    func test_CP232g_aprobarFotoMandaElMenorYLaRutaQueVioElTutorYTraduceFotoCambio() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (204, Data()) }

        try await repo.aprobarFoto(menorId: menor, ruta: "\(menor)/a.jpg")

        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.url?.path, "/rest/v1/rpc/aprobar_foto_del_menor")
        XCTAssertEqual(R.cuerpo(pedido) as? [String: String], ["p_menor": menor, "p_ruta": "\(menor)/a.jpg"])
        servidor.responder = { _ in (400, Data(#"{"code":"22023","message":"foto_cambio","details":null,"hint":null}"#.utf8)) }
        await esperarError(.fotoCambio) { try await repo.aprobarFoto(menorId: self.menor, ruta: "\(self.menor)/a.jpg") }
    }

    func test_CP232f_rutaDeFotoDelMenorLeeProfilesConLaRLS() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        let menor = menor
        servidor.responder = { _ in (200, Data(#"[{"photo_path":"\#(menor)/a.jpg"}]"#.utf8)) }

        let ruta = try await repo.rutaDeFotoDelMenor(menorId: menor)

        XCTAssertEqual(ruta, "\(menor)/a.jpg")
        let pedido = try XCTUnwrap(servidor.pedidos.last)
        XCTAssertEqual(pedido.httpMethod, "GET")
        XCTAssertEqual(pedido.url?.path, "/rest/v1/profiles")
        let consulta = pedido.url?.query?.removingPercentEncoding ?? ""
        XCTAssertTrue(consulta.contains("select=photo_path"), consulta)
        XCTAssertTrue(consulta.contains("id=eq.\(menor)"), consulta)
        servidor.responder = { _ in (200, Data(#"[{"photo_path":null}]"#.utf8)) }
        let sinFoto = try await repo.rutaDeFotoDelMenor(menorId: menor)
        XCTAssertNil(sinFoto)
        servidor.responder = { _ in (200, Data("[]".utf8)) }
        let noLoVe = try await repo.rutaDeFotoDelMenor(menorId: menor)
        XCTAssertNil(noLoVe, "si la RLS no deja ver el perfil, no hay foto")
    }

    // MARK: - Sin red, error del servidor y sin sesión (CP-233)

    func test_CP233a_sinRedEsSinConexion() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in throw URLError(.notConnectedToInternet) }

        await esperarError(.sinConexion) { try await repo.generarCodigo() }
        await esperarError(.sinConexion) { try await repo.vincular(self.codigo()) }
        await esperarError(.sinConexion) { try await repo.autorizar(menorId: self.menor, versionDelAviso: "v0-borrador") }
        await esperarError(.sinConexion) { try await repo.misVinculos() }
    }

    func test_CP233b_otroErrorDelServidorEsServidor() async throws {
        let servidor = ServidorFalsoDePrueba()
        let repo = try await repositorioConSesion(servidor)
        servidor.responder = { _ in (400, Data(#"{"code":"22023","message":"version_desactualizada","details":null,"hint":null}"#.utf8)) }

        await esperarError(.servidor) { try await repo.autorizar(menorId: self.menor, versionDelAviso: "v-vieja") }
        await esperarError(.servidor) { try await repo.generarCodigo() }
    }

    func test_sinSesionNoUsaLaRed() async {
        let servidor = ServidorFalsoDePrueba()
        let cliente = ClienteSupabase(configuracion: R.configuracion, almacen: AlmacenEnMemoriaDePrueba(), fetch: servidor.fetch)
        let repo = RepositorioDeTutelaSupabase(cliente: cliente)

        await esperarError(.servidor) { try await repo.generarCodigo() }
        await esperarError(.servidor) { try await repo.misVinculos() }
        XCTAssertTrue(servidor.pedidos.isEmpty)
    }
}

/// C-05 · P-6: el «hoy» es la fecha civil de la Ciudad de México, no la del teléfono ni la UTC.
final class RelojCivilDelSistemaTests: XCTestCase {
    func test_CP220b_laVisperaALas2330DeLaCDMXSigueSiendoElDiaAnterior() {
        // 2026-12-15 05:30 UTC = 2026-12-14 23:30 en la CDMX (UTC−6, sin horario de verano desde 2022).
        let instante = Date(timeIntervalSince1970: 1_797_312_600)
        let reloj = RelojCivilDelSistema(ahora: { instante })

        XCTAssertEqual(reloj.hoyEnMexico(), FechaCivil(anio: 2026, mes: 12, dia: 14))
    }

    func test_CP220b_aLas0600UTCYaEsElDiaSiguienteEnLaCDMX() {
        let instante = Date(timeIntervalSince1970: 1_797_314_400) // 2026-12-15 06:00 UTC = 00:00 CDMX
        XCTAssertEqual(RelojCivilDelSistema(ahora: { instante }).hoyEnMexico(), FechaCivil(anio: 2026, mes: 12, dia: 15))
    }
}
