import XCTest
@testable import Domain

/// C-05 · CP-224a y CP-236: el código escrito se normaliza y se revisa antes de la red (P-11).
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/CodigoDeVinculoTest.kt.
final class CodigoDeVinculoTests: XCTestCase {
    func test_CP224a_normalizaEspaciosGuionesYMinusculas() throws {
        XCTAssertEqual(try CodigoDeVinculo.desde("abc234").valor, "ABC234")
        XCTAssertEqual(try CodigoDeVinculo.desde("  ABC-234 ").valor, "ABC234")
        XCTAssertEqual(try CodigoDeVinculo.desde("a b c 2 3 4").valor, "ABC234")
        XCTAssertEqual(try CodigoDeVinculo.desde("\tXyZ\n9-8-7").valor, "XYZ987")
    }

    func test_CP224a_rechazaLoQueNoSon6CaracteresDelAlfabeto() {
        for texto in ["", "ABC23", "ABC2345", "ABC10O", "ABCI23", "ABC 23!", "ÁBC234", "ABC_34"] {
            XCTAssertThrowsError(try CodigoDeVinculo.desde(texto), "«\(texto)»") { error in
                XCTAssertEqual(error as? ErrorDeTutela, .formatoInvalido)
            }
        }
    }

    func test_CP224a_elAlfabetoTiene32SimbolosSinConfusiones() {
        XCTAssertEqual(Set(CodigoDeVinculo.alfabeto).count, 32)
        for confuso in ["0", "1", "I", "O"] { XCTAssertFalse(CodigoDeVinculo.alfabeto.contains(confuso)) }
    }
}
