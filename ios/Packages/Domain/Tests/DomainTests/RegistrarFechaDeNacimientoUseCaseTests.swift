import XCTest
@testable import Domain

/// C-05 · CP-222c-d y CP-233a-b: capturar la fecha de un perfil existente y el candado de arranque (D-1).
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/RegistrarFechaDeNacimientoUseCaseTest.kt.
final class RegistrarFechaDeNacimientoUseCaseTests: XCTestCase {
    private let sinFecha = Perfil(usuarioId: "u-1", nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil)
    private let conFecha = Perfil(usuarioId: "u-1", nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil,
                                  fechaDeNacimiento: fechaDeAdulto)

    private func caso(_ repositorio: RepositorioDePerfilFalso) -> RegistrarFechaDeNacimientoUseCase {
        RegistrarFechaDeNacimientoUseCase(validador: ValidadorDeFechaDeNacimiento(), repositorio: repositorio,
                                          reloj: RelojCivilFijo(hoyDePrueba))
    }

    func test_CP222d_guardaLaFechaUnaVez() async throws {
        let repositorio = RepositorioDePerfilFalso(guardado: sinFecha)
        try await caso(repositorio).ejecutar(fechaDeAdulto)
        XCTAssertEqual(repositorio.guardado?.fechaDeNacimiento, fechaDeAdulto)
    }

    func test_CP222d_repetirConLaMismaFechaEsIdempotente() async throws {
        let repositorio = RepositorioDePerfilFalso(guardado: sinFecha)
        try await caso(repositorio).ejecutar(fechaDeAdulto)
        try await caso(repositorio).ejecutar(fechaDeAdulto)
        XCTAssertEqual(repositorio.guardado?.fechaDeNacimiento, fechaDeAdulto)
    }

    func test_CP222d_conOtraFechaEsFechaYaRegistrada() async {
        let repositorio = RepositorioDePerfilFalso(guardado: conFecha)
        let e = await errorDe { try await self.caso(repositorio).ejecutar(fechaDeMenor) }
        XCTAssertEqual(e as? ErrorDePerfil, .fechaYaRegistrada)
        XCTAssertEqual(repositorio.guardado?.fechaDeNacimiento, fechaDeAdulto)
    }

    func test_CP222_fechaInvalidaNoTocaLaRed() async {
        let repositorio = RepositorioDePerfilFalso(guardado: sinFecha)
        for (fecha, esperado) in [(nil, ErrorDePerfil.fechaObligatoria),
                                  (FechaCivil(anio: 2020, mes: 1, dia: 1), .menorDe13),
                                  (FechaCivil(anio: 2030, mes: 1, dia: 1), .fechaFutura)] as [(FechaCivil?, ErrorDePerfil)] {
            let e = await errorDe { try await self.caso(repositorio).ejecutar(fecha) }
            XCTAssertEqual(e as? ErrorDePerfil, esperado)
        }
        XCTAssertEqual(repositorio.bitacora.llamadas, [])
    }

    func test_CP233a_sinRedEsSinConexionYNoGuardaNada() async {
        let repositorio = RepositorioDePerfilFalso(guardado: sinFecha)
        repositorio.errorAlRegistrarFecha = .sinConexion
        let e = await errorDe { try await self.caso(repositorio).ejecutar(fechaDeAdulto) }
        XCTAssertEqual(e as? ErrorDePerfil, .sinConexion)
        XCTAssertNil(repositorio.guardado?.fechaDeNacimiento)
    }

    func test_CP233b_errorDelServidorLlegaYReintentarGuarda() async throws {
        let repositorio = RepositorioDePerfilFalso(guardado: sinFecha)
        repositorio.errorAlRegistrarFecha = .desconocido
        let e = await errorDe { try await self.caso(repositorio).ejecutar(fechaDeAdulto) }
        XCTAssertEqual(e as? ErrorDePerfil, .desconocido)
        repositorio.errorAlRegistrarFecha = nil
        try await caso(repositorio).ejecutar(fechaDeAdulto)
        XCTAssertEqual(repositorio.guardado?.fechaDeNacimiento, fechaDeAdulto)
    }

    func test_CP233c_respuestaPerdidaYReintentoConLaMismaFecha() async throws {
        let repositorio = RepositorioDePerfilFalso(guardado: sinFecha)
        repositorio.errorTrasRegistrarFecha = .sinConexion
        _ = await errorDe { try await self.caso(repositorio).ejecutar(fechaDeAdulto) }
        repositorio.errorTrasRegistrarFecha = nil
        try await caso(repositorio).ejecutar(fechaDeAdulto)
        XCTAssertEqual(repositorio.guardado?.fechaDeNacimiento, fechaDeAdulto)
    }

    // ── CP-222c · HayQuePedirLaFechaDeNacimientoUseCase ──
    func test_CP222c_perfilSinFechaHayQuePedirlaYNoGuardaMarca() async {
        let marca = MarcaDePerfilFalsa()
        let estado = await HayQuePedirLaFechaDeNacimientoUseCase(repositorio: RepositorioDePerfilFalso(guardado: sinFecha), marca: marca)
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(estado, .hayQuePedirla)
        XCTAssertNil(marca.usuarioId)
    }

    func test_CP222c_perfilConFechaEstaListaYGuardaMarca() async {
        let marca = MarcaDePerfilFalsa()
        let estado = await HayQuePedirLaFechaDeNacimientoUseCase(repositorio: RepositorioDePerfilFalso(guardado: conFecha), marca: marca)
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(estado, .lista)
        XCTAssertEqual(marca.usuarioId, "u-1")
    }

    func test_CP222c_sinRedConMarcaEstaListaYSinMarcaEsSinConexion() async {
        let repositorio = RepositorioDePerfilFalso(guardado: sinFecha)
        repositorio.errorAlConsultar = .sinConexion
        let conMarca = await HayQuePedirLaFechaDeNacimientoUseCase(repositorio: repositorio, marca: MarcaDePerfilFalsa(usuarioId: "u-1"))
            .ejecutar(usuarioId: "u-1")
        let sinMarca = await HayQuePedirLaFechaDeNacimientoUseCase(repositorio: repositorio, marca: MarcaDePerfilFalsa())
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(conMarca, .lista)
        XCTAssertEqual(sinMarca, .sinConexion)
    }

    func test_CP222c_elCandadoDePerfilNoGuardaLaMarcaSinFecha() async {
        let marca = MarcaDePerfilFalsa()
        let estado = await HayQueCrearElPerfilUseCase(repositorio: RepositorioDePerfilFalso(guardado: sinFecha), marca: marca)
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(estado, .listo)
        XCTAssertNil(marca.usuarioId)
    }
}
