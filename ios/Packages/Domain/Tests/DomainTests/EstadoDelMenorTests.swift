import XCTest
@testable import Domain

/// C-05 · CP-017 y CP-229 (Domain): cómo funciona la cuenta según su edad y su tutela (D-5, D-9, D-11, P-6).
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/EstadoDelMenorTest.kt.
final class EstadoDelMenorTests: XCTestCase {
    private func estado(fecha: FechaCivil?, vinculos: [Vinculo], hoy: FechaCivil = hoyDePrueba) async throws -> EstadoDelMenor {
        let perfil = RepositorioDePerfilFalso(guardado: Perfil(usuarioId: "u-1", nombre: "Mateo", apellidos: "H", tipos: [.fan],
                                                               rutaDeFoto: nil, fechaDeNacimiento: fecha))
        let tutela = RepositorioDeTutelaFalso()
        tutela.vinculos = vinculos
        return try await ObtenerEstadoDelMenorUseCase(perfil: perfil, tutela: tutela, reloj: RelojCivilFijo(hoy)).ejecutar()
    }

    private func tutor(_ estado: EstadoDelVinculo) -> Vinculo {
        Vinculo(otraPersonaId: "t-1", nombre: "Laura", apellidos: "H", rol: .soyMenor, estado: estado)
    }

    func test_CP017_menorDe15SinTutorEsSinTutor() async throws {
        let resultado = try await estado(fecha: fechaDeMenor, vinculos: [])
        XCTAssertEqual(resultado, .sinTutor)
    }

    func test_CP017_conTutorSinConsentimientoEsFaltaAutorizacion() async throws {
        let resultado = try await estado(fecha: fechaDeMenor, vinculos: [tutor(.faltaAutorizacion)])
        XCTAssertEqual(resultado, .faltaAutorizacion)
    }

    func test_CP017_conConsentimientoEsAutorizado() async throws {
        let resultado = try await estado(fecha: fechaDeMenor, vinculos: [tutor(.faltaAutorizacion), tutor(.autorizado)])
        XCTAssertEqual(resultado, .autorizado)
    }

    func test_CP017_adultoNoAplica() async throws {
        let resultado = try await estado(fecha: fechaDeAdulto, vinculos: [])
        XCTAssertEqual(resultado, .noAplica)
    }

    func test_CP017_sinFechaCuentaComoMenorSinTutor() async throws {
        let resultado = try await estado(fecha: nil, vinculos: [])
        XCTAssertEqual(resultado, .sinTutor)
    }

    func test_CP229_elDiaQueCumple18YaNoEsSinTutor() async throws {
        let resultado = try await estado(fecha: FechaCivil(anio: 2008, mes: 12, dia: 14), vinculos: [tutor(.terminado)])
        XCTAssertEqual(resultado, .noAplica)
    }

    func test_CP229_unVinculoTerminadoNoCuentaComoTutor() async throws {
        let resultado = try await estado(fecha: fechaDeMenor, vinculos: [tutor(.terminado)])
        XCTAssertEqual(resultado, .sinTutor)
    }
}
