import XCTest
@testable import Domain

/// C-03 · CP-014 (varios tipos), CP-173 (todo o nada y Reintentar) y CP-174a-b (dos dispositivos). Orden de C-03 §3.2.
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/CrearPerfilUseCaseTest.kt.
final class CrearPerfilUseCaseTests: XCTestCase {
    private let foto = FotoOriginal(bytes: BytesDePrueba.heic)

    private func datos(tipos: Set<TipoDePerfil> = [.jugador, .padre], foto: FotoOriginal? = nil,
                       fecha: FechaCivil? = fechaDeAdulto) -> DatosDePerfil {
        DatosDePerfil(nombre: "  Daniela ", apellidos: " Pérez López", tipos: tipos, foto: foto, fechaDeNacimiento: fecha)
    }

    private func caso(
        _ repositorio: RepositorioDePerfilFalso,
        procesador: ProcesadorDeFotoFalso? = nil,
        marca: MarcaDePerfilFalsa = MarcaDePerfilFalsa()
    ) -> CrearPerfilUseCase {
        CrearPerfilUseCase(validador: ValidadorDePerfil(), procesador: procesador ?? ProcesadorDeFotoFalso(bitacora: repositorio.bitacora),
                           repositorio: repositorio, marca: marca, reloj: RelojCivilFijo(hoyDePrueba))
    }

    private func error(_ bloque: () async throws -> ResultadoDeCrearPerfil,
                       file: StaticString = #filePath, line: UInt = #line) async -> Error? {
        do {
            let resultado = try await bloque()
            XCTFail("Se esperaba un error y llegó \(resultado)", file: file, line: line)
            return nil
        } catch {
            return error
        }
    }

    func test_CP014_perfilConJugadorYPadreSeGuardaConAmbosTipos() async throws {
        let repositorio = RepositorioDePerfilFalso()
        let marca = MarcaDePerfilFalsa()

        let resultado = try await caso(repositorio, marca: marca).ejecutar(datos(foto: foto))

        let esperado = Perfil(usuarioId: "u-1", nombre: "Daniela", apellidos: "Pérez López", tipos: [.jugador, .padre],
                              rutaDeFoto: "u-1/foto-1.jpg", fechaDeNacimiento: fechaDeAdulto)
        XCTAssertEqual(resultado, .creado(esperado))
        XCTAssertEqual(repositorio.bitacora.llamadas, ["perfilPropio", "procesar", "subirFoto", "crearPerfil"])
        XCTAssertEqual(repositorio.datosRecibidos,
                       [DatosDePerfilNormalizados(nombre: "Daniela", apellidos: "Pérez López", tipos: [.jugador, .padre],
                                                  fechaDeNacimiento: fechaDeAdulto)])
        XCTAssertEqual(repositorio.rutasRecibidas, ["u-1/foto-1.jpg"])
        XCTAssertEqual(repositorio.fotosSubidas.count, 1, "se sube la foto procesada, no la original")
        XCTAssertEqual(marca.usuarioId, "u-1", "P-2: guarda la marca de perfil confirmado")
    }

    func test_CP014_soloFanSinFotoNoSubeNada() async throws {
        let repositorio = RepositorioDePerfilFalso()

        let resultado = try await caso(repositorio).ejecutar(datos(tipos: [.fan]))

        guard case .creado(let perfil) = resultado else { return XCTFail("\(resultado)") }
        XCTAssertNil(perfil.rutaDeFoto)
        XCTAssertEqual(repositorio.bitacora.llamadas, ["perfilPropio", "crearPerfil"])
        XCTAssertEqual(repositorio.rutasRecibidas, [nil])
    }

    func test_CP015_datosInvalidosNoTocanLaRed() async {
        let repositorio = RepositorioDePerfilFalso()

        let e = await error { try await caso(repositorio).ejecutar(DatosDePerfil(nombre: "", apellidos: "x", tipos: [.jugador],
                                                                                    fechaDeNacimiento: fechaDeAdulto)) }

        XCTAssertEqual(e as? ErroresDeValidacionDePerfil, ErroresDeValidacionDePerfil(errores: [.nombreInvalido, .fotoObligatoria]))
        XCTAssertEqual(repositorio.bitacora.llamadas, [])
    }

    func test_CP173a_siFallaLaSubidaDeLaFotoNoSeCreaElPerfilYSePropagaElError() async {
        let repositorio = RepositorioDePerfilFalso()
        repositorio.errorAlSubir = .sinConexion

        let e = await error { try await caso(repositorio).ejecutar(datos(foto: foto)) }

        XCTAssertEqual(e as? ErrorDePerfil, .sinConexion)
        XCTAssertEqual(repositorio.bitacora.llamadas, ["perfilPropio", "procesar", "subirFoto"])
        XCTAssertNil(repositorio.guardado)
    }

    func test_CP173a_siFallaElProcesadoNoSeSubeNiSeCrea() async {
        let repositorio = RepositorioDePerfilFalso()
        let procesador = ProcesadorDeFotoFalso(bitacora: repositorio.bitacora, error: .fotoNoProcesable)

        let e = await error { try await caso(repositorio, procesador: procesador).ejecutar(datos(foto: foto)) }

        XCTAssertEqual(e as? ErrorDePerfil, .fotoNoProcesable)
        XCTAssertEqual(repositorio.bitacora.llamadas, ["perfilPropio", "procesar"])
    }

    func test_CP173b_siFallaCrearPerfilSeBorraLaFotoSubidaYSePropagaElErrorOriginal() async {
        let repositorio = RepositorioDePerfilFalso()
        let marca = MarcaDePerfilFalsa()
        repositorio.errorAlCrear = .desconocido

        let e = await error { try await caso(repositorio, marca: marca).ejecutar(datos(foto: foto)) }

        XCTAssertEqual(e as? ErrorDePerfil, .desconocido)
        XCTAssertEqual(repositorio.bitacora.llamadas,
                       ["perfilPropio", "procesar", "subirFoto", "crearPerfil", "borrarFoto(u-1/foto-1.jpg)"])
        XCTAssertTrue(repositorio.fotos.isEmpty, "no queda foto huérfana")
        XCTAssertNil(repositorio.guardado, "no queda un perfil a medias")
        XCTAssertNil(marca.usuarioId)
    }

    func test_CP173c_siTambienFallaElBorradoLlegaElErrorDeCrearPerfil() async {
        let repositorio = RepositorioDePerfilFalso()
        repositorio.errorAlCrear = .avisoNoAceptado
        repositorio.errorAlBorrar = .sinConexion

        let e = await error { try await caso(repositorio).ejecutar(datos(foto: foto)) }

        XCTAssertEqual(e as? ErrorDePerfil, .avisoNoAceptado)
        XCTAssertEqual(repositorio.borradas, ["u-1/foto-1.jpg"])
    }

    func test_CP173d_reintentarDespuesDeUnFalloCreaElPerfil() async throws {
        let repositorio = RepositorioDePerfilFalso()
        repositorio.errorAlCrear = .sinConexion
        let crear = caso(repositorio)
        _ = await error { try await crear.ejecutar(datos(foto: foto)) }

        repositorio.errorAlCrear = nil
        let resultado = try await crear.ejecutar(datos(foto: foto))

        guard case .creado(let perfil) = resultado else { return XCTFail("\(resultado)") }
        XCTAssertEqual(perfil.rutaDeFoto, "u-1/foto-2.jpg", "cada intento sube con un nombre nuevo")
        XCTAssertEqual(repositorio.fotos, ["u-1/foto-2.jpg"])
    }

    func test_CP173e_sinRedEsSinConexionAntesDeSubirNada() async {
        let repositorio = RepositorioDePerfilFalso()
        repositorio.errorAlConsultar = .sinConexion

        let e = await error { try await caso(repositorio).ejecutar(datos(foto: foto)) }

        XCTAssertEqual(e as? ErrorDePerfil, .sinConexion)
        XCTAssertEqual(repositorio.bitacora.llamadas, ["perfilPropio"])
    }

    func test_CP173f_respuestaPerdidaConElPerfilGuardadoElReintentoDevuelveElExistente() async throws {
        let repositorio = RepositorioDePerfilFalso()
        let marca = MarcaDePerfilFalsa()
        repositorio.errorTrasGuardar = .sinConexion
        let crear = caso(repositorio, marca: marca)
        let e = await error { try await crear.ejecutar(datos(foto: foto)) }
        XCTAssertEqual(e as? ErrorDePerfil, .sinConexion)
        XCTAssertEqual(repositorio.fotos, ["u-1/foto-1.jpg"], "el servidor no borra la foto que usa el perfil")

        repositorio.errorTrasGuardar = nil
        let resultado = try await crear.ejecutar(datos(foto: foto))

        XCTAssertEqual(resultado, .yaExistia(try XCTUnwrap(repositorio.guardado)))
        XCTAssertEqual(repositorio.fotosSubidas.count, 1, "el reintento no sube otra foto")
        XCTAssertEqual(marca.usuarioId, "u-1")
    }

    func test_CP173f_siElReintentoLlegaALaRPCConElPerfilYaGuardadoSeBorraLaFotoNueva() async throws {
        // La consulta del reintento todavía no ve el perfil; la RPC sí (devuelve `creado = false`).
        let existente = Perfil(usuarioId: "u-1", nombre: "Daniela", apellidos: "Pérez López", tipos: [.jugador, .padre],
                               rutaDeFoto: "u-1/foto-anterior.jpg")
        let repositorio = RepositorioDePerfilFalso()
        repositorio.otroDispositivoGanaConPerfil = existente

        let resultado = try await caso(repositorio).ejecutar(datos(foto: foto))

        XCTAssertEqual(resultado, .yaExistia(existente))
        XCTAssertEqual(repositorio.borradas, ["u-1/foto-1.jpg"])
        XCTAssertEqual(repositorio.fotos, ["u-1/foto-anterior.jpg"])
    }

    func test_CP174a_siYaHayPerfilNoSeSubeNiSeCreaNada() async throws {
        let existente = Perfil(usuarioId: "u-1", nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil,
                               fechaDeNacimiento: fechaDeAdulto)
        let repositorio = RepositorioDePerfilFalso(guardado: existente)
        let marca = MarcaDePerfilFalsa()

        let resultado = try await caso(repositorio, marca: marca).ejecutar(datos(foto: foto))

        XCTAssertEqual(resultado, .yaExistia(existente))
        XCTAssertEqual(repositorio.bitacora.llamadas, ["perfilPropio"])
        XCTAssertEqual(marca.usuarioId, "u-1")
    }

    func test_CP174b_carreraEnLaRPCDevuelveElPerfilDelOtroDispositivoYBorraLaFotoPropia() async throws {
        let delOtro = Perfil(usuarioId: "u-1", nombre: "Ana", apellidos: "Ruiz", tipos: [.arbitro], rutaDeFoto: "u-1/del-otro.jpg",
                             fechaDeNacimiento: fechaDeAdulto)
        let repositorio = RepositorioDePerfilFalso()
        repositorio.otroDispositivoGanaConPerfil = delOtro
        let marca = MarcaDePerfilFalsa()

        let resultado = try await caso(repositorio, marca: marca).ejecutar(datos(foto: foto))

        XCTAssertEqual(resultado, .yaExistia(delOtro))
        XCTAssertEqual(repositorio.borradas, ["u-1/foto-1.jpg"])
        XCTAssertEqual(repositorio.fotos, ["u-1/del-otro.jpg"])
        XCTAssertEqual(marca.usuarioId, "u-1")
    }

    func test_CP174b_carreraSinFotoPropiaNoBorraNada() async throws {
        let delOtro = Perfil(usuarioId: "u-1", nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil)
        let repositorio = RepositorioDePerfilFalso()
        repositorio.otroDispositivoGanaConPerfil = delOtro

        let resultado = try await caso(repositorio).ejecutar(datos(tipos: [.fan]))

        XCTAssertEqual(resultado, .yaExistia(delOtro))
        XCTAssertEqual(repositorio.borradas, [])
    }

    // ── C-05 · CP-222a y CP-222c ──
    func test_CP222a_sinFechaEsErrorDeValidacionSinTocarLaRed() async {
        let repositorio = RepositorioDePerfilFalso()
        let e = await error { try await caso(repositorio).ejecutar(datos(tipos: [.fan], fecha: nil)) }
        XCTAssertEqual(e as? ErroresDeValidacionDePerfil, ErroresDeValidacionDePerfil(errores: [.fechaObligatoria]))
        XCTAssertEqual(repositorio.bitacora.llamadas, [])
    }

    func test_CP230_unMenorQueEligeMedicoNoTocaLaRed() async {
        let repositorio = RepositorioDePerfilFalso()
        let e = await error { try await caso(repositorio).ejecutar(datos(tipos: [.medico], foto: foto, fecha: fechaDeMenor)) }
        XCTAssertEqual(e as? ErroresDeValidacionDePerfil, ErroresDeValidacionDePerfil(errores: [.medicoMenorDeEdad]))
        XCTAssertEqual(repositorio.bitacora.llamadas, [])
    }

    func test_CP222c_laFechaLlegaALaRPC() async throws {
        let repositorio = RepositorioDePerfilFalso()
        _ = try await caso(repositorio).ejecutar(datos(tipos: [.fan], fecha: fechaDeMenor))
        XCTAssertEqual(repositorio.datosRecibidos.first?.fechaDeNacimiento, fechaDeMenor)
    }

    func test_CP222c_siElPerfilExistenteNoTieneFechaNoSeGuardaLaMarca() async throws {
        let existente = Perfil(usuarioId: "u-1", nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil)
        let marca = MarcaDePerfilFalsa()
        _ = try await caso(RepositorioDePerfilFalso(guardado: existente), marca: marca).ejecutar(datos(tipos: [.fan]))
        XCTAssertNil(marca.usuarioId)
    }
}
