import XCTest
import Domain
@testable import Presentation

/// C-05 · «Tu fecha de nacimiento» (CP-222d, CP-233, CP-235c). Espejo de
/// android/presentation/src/test/kotlin/mx/rugbyapp/presentation/cuentas/FechaDeNacimientoViewModelTest.kt.
@MainActor
final class FechaDeNacimientoViewModelTests: XCTestCase {
    private func vm(_ perfil: PerfilFalso) -> FechaDeNacimientoViewModel {
        FechaDeNacimientoViewModel(registrar: RegistrarFechaDeNacimientoUseCase(
            validador: ValidadorDeFechaDeNacimiento(), repositorio: perfil, reloj: RelojFijo()))
    }

    func test_CP222d_guardaLaFechaElegida() async {
        let perfil = PerfilFalso()
        let modelo = vm(perfil)
        modelo.elegir(anio: 2011, mes: 6, dia: 1)

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .guardada)
        XCTAssertEqual(perfil.fechasRegistradas, [FechaCivil(anio: 2011, mes: 6, dia: 1)])
    }

    func test_CP222d_sinFechaNoUsaLaRed() async {
        let perfil = PerfilFalso()
        let modelo = vm(perfil)

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .editando(error: .fechaObligatoria))
        XCTAssertEqual(perfil.fechasRegistradas, [])
    }

    func test_CP235c_conMenosDe13SeMuestraElMensajeDeC10() async {
        let modelo = vm(PerfilFalso())
        modelo.elegir(anio: 2014, mes: 1, dia: 1)

        await modelo.guardar()

        XCTAssertTrue(modelo.esMenorDe13)
    }

    func test_CP233a_sinRedReintentarConservaLaFecha() async {
        let perfil = PerfilFalso()
        perfil.error = .sinConexion
        let modelo = vm(perfil)
        modelo.elegir(anio: 1990, mes: 5, dia: 10)

        await modelo.guardar()
        XCTAssertEqual(modelo.estado, .error(.sinConexion))
        XCTAssertEqual(TextosDeTutela.sinConexionAlGuardarLaFecha, "No pudimos guardar tu fecha. Revisa tu conexión")
        XCTAssertEqual(modelo.fecha, FechaCivil(anio: 1990, mes: 5, dia: 10))

        perfil.error = nil
        await modelo.reintentar()
        XCTAssertEqual(perfil.fechasRegistradas, [FechaCivil(anio: 1990, mes: 5, dia: 10)])
    }

    func test_CP222d_siOtroDispositivoYaLaGuardoSeDaPorGuardada() async {
        let perfil = PerfilFalso()
        perfil.error = .fechaYaRegistrada
        let modelo = vm(perfil)
        modelo.elegir(anio: 1990, mes: 5, dia: 10)

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .guardada, "la App vuelve a leer el perfil (§3.6)")
    }
}
