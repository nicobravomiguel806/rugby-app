import XCTest
@testable import Domain

/// C-03 · CP-177a-d: sin perfil no se entra a la app (CA-7) y el arranque sin red (P-2).
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/HayQueCrearElPerfilUseCaseTest.kt.
final class HayQueCrearElPerfilUseCaseTests: XCTestCase {
    private let perfil = Perfil(usuarioId: "u-1", nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil,
                                fechaDeNacimiento: fechaDeAdulto)

    func test_CP177a_trasAceptarElAvisoUnaCuentaNuevaTieneQueCrearElPerfil() async {
        let estado = await HayQueCrearElPerfilUseCase(repositorio: RepositorioDePerfilFalso(), marca: MarcaDePerfilFalsa())
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(estado, .hayQueCrearlo)
    }

    func test_CP177b_alArrancarConSesionYSinPerfilHayQueCrearlo() async {
        let marca = MarcaDePerfilFalsa()
        let estado = await HayQueCrearElPerfilUseCase(repositorio: RepositorioDePerfilFalso(), marca: marca)
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(estado, .hayQueCrearlo)
        XCTAssertNil(marca.usuarioId)
    }

    func test_CP177c_conPerfilEstaListoYGuardaLaMarca() async {
        let marca = MarcaDePerfilFalsa()
        let estado = await HayQueCrearElPerfilUseCase(repositorio: RepositorioDePerfilFalso(guardado: perfil), marca: marca)
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(estado, .listo)
        XCTAssertEqual(marca.usuarioId, "u-1")
    }

    func test_CP177d_sinRedConLaMarcaDeEseUsuarioEstaListo() async {
        let repositorio = RepositorioDePerfilFalso()
        repositorio.errorAlConsultar = .sinConexion
        let estado = await HayQueCrearElPerfilUseCase(repositorio: repositorio, marca: MarcaDePerfilFalsa(usuarioId: "u-1"))
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(estado, .listo)
    }

    func test_CP177d_sinRedSinMarcaOConLaDeOtroUsuarioEsSinConexion() async {
        let repositorio = RepositorioDePerfilFalso()
        repositorio.errorAlConsultar = .sinConexion
        for marca in [MarcaDePerfilFalsa(), MarcaDePerfilFalsa(usuarioId: "u-2")] {
            let estado = await HayQueCrearElPerfilUseCase(repositorio: repositorio, marca: marca).ejecutar(usuarioId: "u-1")
            XCTAssertEqual(estado, .sinConexion)
        }
    }

    func test_CP177d_unErrorDelServidorSeTrataIgualQueSinRed() async {
        let repositorio = RepositorioDePerfilFalso()
        repositorio.errorAlConsultar = .desconocido
        let sinMarca = await HayQueCrearElPerfilUseCase(repositorio: repositorio, marca: MarcaDePerfilFalsa()).ejecutar(usuarioId: "u-1")
        let conMarca = await HayQueCrearElPerfilUseCase(repositorio: repositorio, marca: MarcaDePerfilFalsa(usuarioId: "u-1"))
            .ejecutar(usuarioId: "u-1")
        XCTAssertEqual(sinMarca, .sinConexion)
        XCTAssertEqual(conMarca, .listo)
    }

    func test_CP177_obtenerPerfilPropioDevuelveElDelServidor() async throws {
        let conPerfil = try await ObtenerPerfilPropioUseCase(repositorio: RepositorioDePerfilFalso(guardado: perfil)).ejecutar()
        let sinPerfil = try await ObtenerPerfilPropioUseCase(repositorio: RepositorioDePerfilFalso()).ejecutar()
        XCTAssertEqual(conPerfil, perfil)
        XCTAssertNil(sinPerfil)
    }
}
