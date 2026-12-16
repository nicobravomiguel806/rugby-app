import XCTest
import Domain
@testable import Presentation

/// C-05 · «Tu fecha de nacimiento» (CP-222d, CP-233, CP-235c). Espejo de
/// android/presentation/src/test/kotlin/mx/rugbyapp/presentation/cuentas/FechaDeNacimientoViewModelTest.kt.
@MainActor
final class FechaDeNacimientoViewModelTests: XCTestCase {
    private func vm(_ perfil: PerfilFalso, reloj: RelojFijo = RelojFijo()) -> FechaDeNacimientoViewModel {
        FechaDeNacimientoViewModel(registrar: RegistrarFechaDeNacimientoUseCase(
            validador: ValidadorDeFechaDeNacimiento(), repositorio: perfil, reloj: reloj), reloj: reloj)
    }

    /// R-1 (C-05 §7): «Usar esta fecha» propone «hoy − 18 años» con el hoy de la CDMX, no con el del dispositivo. A las
    /// 2026-12-15 00:30 UTC (el teléfono o el runner del CI en UTC) en la CDMX todavía es 2026-12-14 18:30: la propuesta
    /// es 2008-12-14 (cumple 18 hoy, adulto), no 2008-12-15 (menor).
    func test_CP235d_laFechaPropuestaUsaElHoyDeLaCDMX() {
        let modelo = vm(PerfilFalso(), reloj: RelojFijo(hoy: FechaCivil(anio: 2026, mes: 12, dia: 14)))

        XCTAssertEqual(modelo.fechaPropuesta, FechaCivil(anio: 2008, mes: 12, dia: 14))
        XCTAssertEqual(CalculadoraDeEdad().etapa(nacimiento: modelo.fechaPropuesta, hoy: FechaCivil(anio: 2026, mes: 12, dia: 14)), .adulto)

        let bisiesto = vm(PerfilFalso(), reloj: RelojFijo(hoy: FechaCivil(anio: 2028, mes: 2, dia: 29)))
        XCTAssertEqual(bisiesto.fechaPropuesta, FechaCivil(anio: 2010, mes: 2, dia: 28), "sin 29 de febrero en 2010: el día anterior, ya adulto")
        XCTAssertEqual(CalculadoraDeEdad().etapa(nacimiento: bisiesto.fechaPropuesta, hoy: FechaCivil(anio: 2028, mes: 2, dia: 29)), .adulto)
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
