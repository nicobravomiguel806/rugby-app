import XCTest
@testable import Domain

/// C-05 · CP-227 (Domain) y CP-233a, CP-233d: el tutor acepta el aviso en nombre del menor (D-11).
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/AutorizarMenorUseCaseTest.kt.
final class AutorizarMenorUseCaseTests: XCTestCase {
    func test_CP227_mandaLaVersionVigenteDelAviso() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        let registrado = try await AutorizarMenorUseCase(repositorio: repositorio).ejecutar(menorId: "m-1")
        XCTAssertTrue(registrado)
        XCTAssertEqual(repositorio.versionesRecibidas, [AvisoDePrivacidad.versionVigente])
    }

    func test_CP227d_aceptarDosVecesLaMismaVersionNoDuplica() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        let caso = AutorizarMenorUseCase(repositorio: repositorio)
        let primero = try await caso.ejecutar(menorId: "m-1")
        let segundo = try await caso.ejecutar(menorId: "m-1")
        XCTAssertEqual([primero, segundo], [true, false])
        XCTAssertEqual(repositorio.consentimientos.count, 1)
    }

    func test_CP227a_unNoTutorRecibeNoEresTutor() async {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.errorAlAutorizar = .noEresTutor
        let e = await errorDe { try await AutorizarMenorUseCase(repositorio: repositorio).ejecutar(menorId: "m-1") }
        XCTAssertEqual(e as? ErrorDeTutela, .noEresTutor)
    }

    func test_CP233a_sinRedEsSinConexion() async {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.errorAlAutorizar = .sinConexion
        let e = await errorDe { try await AutorizarMenorUseCase(repositorio: repositorio).ejecutar(menorId: "m-1") }
        XCTAssertEqual(e as? ErrorDeTutela, .sinConexion)
        XCTAssertTrue(repositorio.consentimientos.isEmpty)
    }

    func test_CP233d_dosDispositivosAutorizanALaVezYQuedaUnaFila() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        let caso = AutorizarMenorUseCase(repositorio: repositorio)
        async let a = caso.ejecutar(menorId: "m-1")
        async let b = caso.ejecutar(menorId: "m-1")
        let resultados = try await [a, b]
        XCTAssertEqual(resultados.filter { $0 }.count, 1)
        XCTAssertEqual(repositorio.consentimientos.count, 1)
    }
}
