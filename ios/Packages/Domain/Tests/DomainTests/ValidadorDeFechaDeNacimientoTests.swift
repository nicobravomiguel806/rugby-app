import XCTest
@testable import Domain

/// C-05 · CP-221: la fecha de nacimiento que se captura (D-1, D-3, P-7).
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/ValidadorDeFechaDeNacimientoTest.kt.
final class ValidadorDeFechaDeNacimientoTests: XCTestCase {
    private let validador = ValidadorDeFechaDeNacimiento()
    private let hoy = FechaCivil(anio: 2026, mes: 12, dia: 14)

    func test_CP221_fechaFuturaEsFechaFutura() {
        XCTAssertEqual(validador.validar(FechaCivil(anio: 2026, mes: 12, dia: 15), hoy: hoy), .fechaFutura)
    }

    func test_CP221_anteriorA1900EsFueraDeRango() {
        XCTAssertEqual(validador.validar(FechaCivil(anio: 1899, mes: 12, dia: 31), hoy: hoy), .fechaFueraDeRango)
        XCTAssertNil(validador.validar(FechaCivil(anio: 1900, mes: 1, dia: 1), hoy: hoy))
    }

    func test_CP221_unDiaQueNoExisteEsFueraDeRango() {
        XCTAssertEqual(validador.validar(FechaCivil(anio: 2009, mes: 2, dia: 29), hoy: hoy), .fechaFueraDeRango)
        XCTAssertEqual(validador.validar(FechaCivil(anio: 2009, mes: 13, dia: 1), hoy: hoy), .fechaFueraDeRango)
    }

    func test_CP221_menorDe13EsMenorDe13() {
        XCTAssertEqual(validador.validar(FechaCivil(anio: 2013, mes: 12, dia: 15), hoy: hoy), .menorDe13)
    }

    func test_CP221_nulaEsFechaObligatoria() {
        XCTAssertEqual(validador.validar(nil, hoy: hoy), .fechaObligatoria)
    }

    func test_CP221_treceExactosEsValida() {
        XCTAssertNil(validador.validar(FechaCivil(anio: 2013, mes: 12, dia: 14), hoy: hoy))
    }
}
