import XCTest
import Domain
@testable import Presentation

/// C-05 · «Código de vínculo» (CP-224, CP-234b). Espejo de
/// android/presentation/src/test/kotlin/mx/rugbyapp/presentation/cuentas/CodigoDeVinculoViewModelTest.kt.
@MainActor
final class CodigoDeVinculoViewModelTests: XCTestCase {
    func test_CP234b_elCodigoMostradoIndicaCuandoVence() async {
        let tutela = TutelaFalsa() // vence 2026-12-16 18:30 UTC = 12:30 p. m. en la CDMX
        let vm = CodigoDeVinculoViewModel(generar: GenerarCodigoDeVinculoUseCase(repositorio: tutela), esAdulto: true,
                                          zona: TimeZone(identifier: "America/Mexico_City")!)

        await vm.cargar()

        XCTAssertEqual(vm.codigo, "K7M2QX")
        let vence = try? XCTUnwrap(vm.vence)
        XCTAssertTrue(vence?.hasPrefix("Vence el 16 de diciembre") ?? false, vence ?? "")
        XCTAssertTrue(vence?.contains("12:30") ?? false, vence ?? "")
        XCTAssertEqual(vm.aviso, "Compártelo solo con tu hijo o hija")
    }

    func test_CP233a_sinRedMuestraElErrorYReintentarLoPideOtraVez() async {
        let tutela = TutelaFalsa()
        tutela.error = .sinConexion
        let vm = CodigoDeVinculoViewModel(generar: GenerarCodigoDeVinculoUseCase(repositorio: tutela), esAdulto: false)

        await vm.cargar()
        XCTAssertEqual(vm.estado, .error(.sinConexion))
        XCTAssertNil(vm.vence)

        tutela.error = nil
        await vm.cargar()
        XCTAssertEqual(vm.codigo, "K7M2QX")
        XCTAssertEqual(vm.aviso, "Compártelo solo con tu mamá, papá o tutor")
    }
}
