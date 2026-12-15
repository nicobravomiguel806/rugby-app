import XCTest

/// C-05 · CP-235 (UI): el gate de la fecha de nacimiento y la entrada a la tutela (§3.8), con el escenario de fakes de
/// `EscenarioDePruebaDePerfil` (solo Debug, sin red real). CP-235b está en `CrearPerfilUITests.test_CP177_tiposDatosYMiPerfil`;
/// CP-235c (menos de 13) en las pruebas de ViewModel. Espejo en Android: app/src/androidTest/kotlin/mx/rugbyapp/app/TutelaTest.kt.
final class TutelaUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func arrancar(_ escenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["RUGBYAPP_ESCENARIO_PERFIL"] = escenario
        app.launch()
        return app
    }

    func test_CP235a_perfilSinFechaPideLaFechaAntesDeInicioYNoSePuedeSaltar() {
        let app = arrancar("conPerfilSinFecha")

        XCTAssertTrue(app.navigationBars["Tu fecha de nacimiento"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["La necesitamos para proteger a los menores de edad"].exists)
        XCTAssertTrue(app.buttons["fecha.cerrarSesion"].exists, "la única salida es cerrar sesión")
        XCTAssertFalse(app.navigationBars.buttons["Back"].exists)
        app.buttons["fecha.guardar"].tap()
        XCTAssertTrue(app.staticTexts["fecha.error"].waitForExistence(timeout: 5), "sin fecha no se guarda")
    }

    func test_CP235d_elAdultoVeVincularAMiHijoYGeneraUnCodigo() {
        let app = arrancar("conPerfilSinFecha")
        XCTAssertTrue(app.buttons["fecha.usar"].waitForExistence(timeout: 10))
        app.buttons["fecha.usar"].tap()
        app.buttons["fecha.guardar"].tap()

        XCTAssertTrue(app.navigationBars["Mi perfil"].waitForExistence(timeout: 10))
        let vincular = app.buttons["miPerfil.vincular"]
        XCTAssertTrue(vincular.waitForExistence(timeout: 5))
        XCTAssertEqual(vincular.label, "Vincular a mi hijo")
        vincular.tap()

        XCTAssertTrue(app.navigationBars["Vincular a mi hijo"].waitForExistence(timeout: 5))
        app.buttons["vinculos.generar"].tap()
        XCTAssertTrue(app.staticTexts["codigo.valor"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["codigo.valor"].label, "K7M2QX")
        XCTAssertTrue(app.staticTexts["codigo.vence"].label.hasPrefix("Vence el"))
    }

    func test_CP235d_elMenorVeVincularAMiTutorYQueFuncionaComoFan() {
        let app = arrancar("menorSinFecha")
        XCTAssertTrue(app.buttons["fecha.usar"].waitForExistence(timeout: 10))
        app.buttons["fecha.usar"].tap()
        app.buttons["fecha.guardar"].tap()

        XCTAssertTrue(app.navigationBars["Mi perfil"].waitForExistence(timeout: 10))
        let vincular = app.buttons["miPerfil.vincular"]
        XCTAssertTrue(vincular.waitForExistence(timeout: 5))
        XCTAssertEqual(vincular.label, "Vincular a mi tutor")
        XCTAssertTrue(app.staticTexts["miPerfil.avisoDelMenor"].waitForExistence(timeout: 5), "CP-234d")
    }

    /// R-2 (PO 2026-12-15): con sesión, perfil y fecha, la hoja «Cuenta» lleva a «Mi perfil» y de ahí a Mis vínculos.
    func test_CP237b_conPerfilLaHojaCuentaLlevaAMiPerfilYAMisVinculos() {
        let app = arrancar("conPerfil")
        XCTAssertTrue(app.buttons["Cuenta"].waitForExistence(timeout: 10))
        app.buttons["Cuenta"].tap()

        let miPerfil = app.buttons["acceso.miPerfil"]
        XCTAssertTrue(miPerfil.waitForExistence(timeout: 10))
        XCTAssertEqual(miPerfil.label, "Mi perfil")
        miPerfil.tap()

        XCTAssertTrue(app.navigationBars["Mi perfil"].waitForExistence(timeout: 10))
        let vincular = app.buttons["miPerfil.vincular"]
        XCTAssertTrue(vincular.waitForExistence(timeout: 5))
        XCTAssertEqual(vincular.label, "Vincular a mi hijo")
        vincular.tap()

        XCTAssertTrue(app.navigationBars["Vincular a mi hijo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["vinculos.generar"].exists)
    }
}
