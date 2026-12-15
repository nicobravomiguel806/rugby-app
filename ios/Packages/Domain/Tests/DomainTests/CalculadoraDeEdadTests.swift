import XCTest
@testable import Domain

/// C-05 · CP-220 (a, c) y CP-236: la edad y la etapa en los límites, con el 29 de febrero que cumple el 1 de marzo en
/// años no bisiestos (P-6). La misma tabla está en CalculadoraDeEdadTest.kt y, para SQL, en 96_tutela_de_menores (C05-1).
/// CP-220b (hora de la CDMX) está en Data: RelojCivilDelSistemaTests.
final class CalculadoraDeEdadTests: XCTestCase {
    private let calculadora = CalculadoraDeEdad()
    private func f(_ a: Int, _ m: Int, _ d: Int) -> FechaCivil { FechaCivil(anio: a, mes: m, dia: d) }

    func test_CP220a_etapaEnLosLimites() {
        let hoy = f(2026, 12, 14)
        XCTAssertEqual(calculadora.etapa(nacimiento: f(2013, 12, 15), hoy: hoy), .menorDe13, "12 años y 364 días")
        XCTAssertEqual(calculadora.etapa(nacimiento: f(2013, 12, 14), hoy: hoy), .menor, "13 exactos")
        XCTAssertEqual(calculadora.etapa(nacimiento: f(2008, 12, 15), hoy: hoy), .menor, "17 años y 364 días")
        XCTAssertEqual(calculadora.etapa(nacimiento: f(2008, 12, 14), hoy: hoy), .adulto, "18 exactos")
        XCTAssertNil(calculadora.etapa(nacimiento: nil, hoy: hoy), "sin fecha: edad desconocida")
    }

    func test_CP220a_edadEnAniosCumplidos() {
        XCTAssertEqual(calculadora.edad(nacimiento: f(2011, 6, 1), hoy: f(2026, 12, 14)), 15)
        XCTAssertEqual(calculadora.edad(nacimiento: f(2008, 12, 15), hoy: f(2026, 12, 14)), 17)
        XCTAssertEqual(calculadora.edad(nacimiento: f(2008, 12, 14), hoy: f(2026, 12, 14)), 18)
        XCTAssertEqual(calculadora.edad(nacimiento: f(1990, 1, 1), hoy: f(2026, 12, 31)), 36)
    }

    func test_CP220c_nacidoEl29DeFebreroCumpleEl1DeMarzoEnAniosNoBisiestos() {
        let nacimiento = f(2008, 2, 29)
        XCTAssertEqual(calculadora.cumpleanos(nacimiento, anios: 18), f(2026, 3, 1))
        XCTAssertEqual(calculadora.cumpleanos(nacimiento, anios: 16), f(2024, 2, 29), "en año bisiesto, el 29")
        XCTAssertEqual(calculadora.cumpleanos(f(2008, 3, 1), anios: 18), f(2026, 3, 1))
        XCTAssertEqual(calculadora.etapa(nacimiento: nacimiento, hoy: f(2026, 2, 28)), .menor, "el 28 sigue siendo menor")
        XCTAssertEqual(calculadora.etapa(nacimiento: nacimiento, hoy: f(2026, 3, 1)), .adulto)
        XCTAssertEqual(calculadora.edad(nacimiento: nacimiento, hoy: f(2026, 2, 28)), 17)
        XCTAssertEqual(calculadora.edad(nacimiento: nacimiento, hoy: f(2024, 2, 29)), 16)
    }

    func test_CP220c_el13DeQuienNacioEl29DeFebrero() {
        XCTAssertEqual(calculadora.etapa(nacimiento: f(2012, 2, 29), hoy: f(2025, 2, 28)), .menorDe13)
        XCTAssertEqual(calculadora.etapa(nacimiento: f(2012, 2, 29), hoy: f(2025, 3, 1)), .menor)
    }

    func test_CP236_fechaCivilOrdenaYSeLeeEnISO() {
        XCTAssertLessThan(f(2008, 12, 14), f(2008, 12, 15))
        XCTAssertLessThan(f(2008, 11, 30), f(2008, 12, 1))
        XCTAssertEqual(f(2008, 2, 9).description, "2008-02-09")
        XCTAssertEqual(FechaCivil.desdeISO("2008-02-29"), f(2008, 2, 29))
        XCTAssertNil(FechaCivil.desdeISO("2009-02-29"))
        XCTAssertNil(FechaCivil.desdeISO("2009-2-1"))
        XCTAssertNil(FechaCivil.desdeISO("hola"))
    }
}
