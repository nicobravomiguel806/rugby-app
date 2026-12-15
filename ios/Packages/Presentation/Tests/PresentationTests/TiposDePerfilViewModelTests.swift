import XCTest
import Domain
@testable import Presentation

/// C-03 · «¿Cómo participas?» (CA-1, CA-2). Espejo de
/// android/presentation/src/test/kotlin/mx/rugbyapp/presentation/cuentas/TiposDePerfilViewModelTest.kt.
@MainActor
final class TiposDePerfilViewModelTests: XCTestCase {
    func test_CP171c_fanVieneMarcadoYLosChipsEnOrdenFijo() {
        let vm = TiposDePerfilViewModel(tipos: [.fan])

        XCTAssertEqual(vm.tipos, [.fan])
        XCTAssertEqual(vm.opciones, [.fan, .jugador, .entrenador, .manager, .medico, .arbitro, .padre], "Médico sin candado (CA-3)")
    }

    func test_CP014_seEligenVariosTiposYFanSeDesmarca() {
        let vm = TiposDePerfilViewModel(tipos: [.fan])

        vm.alternar(.jugador)
        vm.alternar(.padre)
        vm.alternar(.fan)

        XCTAssertEqual(vm.tipos, [.jugador, .padre])
        XCTAssertTrue(vm.continuar())
        XCTAssertNil(vm.error)
    }

    func test_CP171b_sinTiposNoContinua() {
        let vm = TiposDePerfilViewModel(tipos: [.fan])

        vm.alternar(.fan)

        XCTAssertFalse(vm.continuar())
        XCTAssertEqual(vm.error, .sinTipos)
        vm.alternar(.arbitro)
        XCTAssertNil(vm.error, "al elegir otro tipo se quita el error")
        XCTAssertTrue(vm.continuar())
    }
}
