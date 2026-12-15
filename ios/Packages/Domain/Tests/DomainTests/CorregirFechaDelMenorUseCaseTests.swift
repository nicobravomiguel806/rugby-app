import XCTest
@testable import Domain

/// C-05 · CP-231 (Domain): el tutor vigente corrige la fecha del menor (D-10, P-8).
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/CorregirFechaDelMenorUseCaseTest.kt.
final class CorregirFechaDelMenorUseCaseTests: XCTestCase {
    private func caso(_ repositorio: RepositorioDeTutelaFalso) -> CorregirFechaDelMenorUseCase {
        CorregirFechaDelMenorUseCase(validador: ValidadorDeFechaDeNacimiento(), repositorio: repositorio, reloj: RelojCivilFijo(hoyDePrueba))
    }

    func test_CP231a_elTutorCorrigeLaFecha() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        try await caso(repositorio).ejecutar(menorId: "m-1", fecha: FechaCivil(anio: 2011, mes: 7, dia: 2))
        XCTAssertEqual(repositorio.fechasCorregidas, [FechaCivil(anio: 2011, mes: 7, dia: 2)])
    }

    func test_CP231b_unNoTutorRecibeNoEresTutor() async {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.errorAlCorregir = .noEresTutor
        let e = await errorDe { try await self.caso(repositorio).ejecutar(menorId: "m-1", fecha: fechaDeMenor) }
        XCTAssertEqual(e as? ErrorDeTutela, .noEresTutor)
    }

    func test_CP231c_conMenosDe13EsMenorDe13SinRed() async {
        let repositorio = RepositorioDeTutelaFalso()
        let e = await errorDe { try await self.caso(repositorio).ejecutar(menorId: "m-1", fecha: FechaCivil(anio: 2014, mes: 1, dia: 1)) }
        XCTAssertEqual(e as? ErrorDePerfil, .menorDe13)
        XCTAssertEqual(repositorio.bitacora.llamadas, [])
    }

    func test_CP231d_unaFechaDeAdultoSeMandaAlServidor() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        try await caso(repositorio).ejecutar(menorId: "m-1", fecha: fechaDeAdulto)
        XCTAssertEqual(repositorio.fechasCorregidas, [fechaDeAdulto], "la tutela termina sola en el servidor (P-8)")
    }
}
