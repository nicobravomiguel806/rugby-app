import XCTest

/// C-03 · CP-177 (UI): sin perfil no se entra a la app (CA-7, P-2) y el camino tipos → datos → Mi perfil (§3.8), con el
/// escenario de fakes de `EscenarioDePruebaDePerfil` (solo Debug, sin red real).
/// Espejo en Android: app/src/androidTest/kotlin/mx/rugbyapp/app/CrearPerfilTest.kt.
final class CrearPerfilUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func arrancar(_ escenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["RUGBYAPP_ESCENARIO_PERFIL"] = escenario
        app.launch()
        return app
    }

    func test_CP177a_trasAceptarElAvisoSePideElPerfil() {
        let app = arrancar("avisoPendiente")

        let casilla = app.descendants(matching: .any)["aviso.obligatorio"]
        XCTAssertTrue(casilla.waitForExistence(timeout: 10), "al arrancar sin aviso se pide el aviso")
        casilla.tap()
        app.buttons["aviso.aceptar"].tap()

        XCTAssertTrue(app.navigationBars["¿Cómo participas?"].waitForExistence(timeout: 10))
    }

    func test_CP177b_alArrancarConSesionYAvisoSinPerfilSePideElPerfil() {
        let app = arrancar("sinPerfil")

        XCTAssertTrue(app.navigationBars["¿Cómo participas?"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tipos.fan"].isSelected, "Fan viene marcado (CA-2)")
        XCTAssertTrue(app.buttons["tipos.medico"].isEnabled, "Médico sin candado (CA-3)")
        XCTAssertTrue(app.buttons["perfil.cerrarSesion"].exists, "la única salida es cerrar sesión")
        XCTAssertFalse(app.navigationBars.buttons["Back"].exists)
    }

    func test_CP177c_conPerfilEntraAInicio() {
        let app = arrancar("conPerfil")

        XCTAssertTrue(app.buttons["Cuenta"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["¿Cómo participas?"].waitForExistence(timeout: 3))
    }

    func test_CP177d_sinRedYSinMarcaMuestraNecesitasConexion() {
        let app = arrancar("sinRed")

        XCTAssertTrue(app.staticTexts["Necesitas conexión para crear tu perfil"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["perfil.sinConexion.reintentar"].exists)
    }

    func test_CP177d_sinRedConLaMarcaEntraAInicio() {
        let app = arrancar("sinRedConMarca")

        XCTAssertTrue(app.buttons["Cuenta"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Necesitas conexión para crear tu perfil"].waitForExistence(timeout: 3))
    }

    func test_CP177_tiposDatosYMiPerfil() {
        let app = arrancar("sinPerfil")
        XCTAssertTrue(app.navigationBars["¿Cómo participas?"].waitForExistence(timeout: 10))

        // Jugador hace la foto obligatoria (CA-5).
        app.buttons["tipos.jugador"].tap()
        app.buttons["tipos.continuar"].tap()
        XCTAssertTrue(app.navigationBars["Crea tu perfil"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["perfil.foto.requisito"].label, "Foto · Obligatoria")
        XCTAssertEqual(app.textFields["perfil.nombre"].value as? String, "Daniela", "precarga (P-5)")
        XCTAssertEqual(app.textFields["perfil.apellidos"].value as? String, "Pérez López")
        app.buttons["perfil.guardar"].tap()
        XCTAssertTrue(app.staticTexts["perfil.foto.error"].waitForExistence(timeout: 5))

        // «Atrás» vuelve a los tipos sin perder lo marcado; solo Fan → foto opcional.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["tipos.jugador"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["tipos.jugador"].isSelected)
        app.buttons["tipos.jugador"].tap()
        app.buttons["tipos.continuar"].tap()
        XCTAssertTrue(app.staticTexts["perfil.foto.requisito"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["perfil.foto.requisito"].label, "Foto · Opcional")
        // C-05 · CP-235b: la fecha de nacimiento es obligatoria; «Usar esta fecha» toma la que muestra el selector (adulto).
        app.swipeUp()
        app.buttons["fecha.usar"].tap()

        app.buttons["perfil.guardar"].tap()

        XCTAssertTrue(app.navigationBars["Mi perfil"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["miPerfil.nombre"].label, "Daniela Pérez López")
        XCTAssertTrue(app.staticTexts["miPerfil.tipo.fan"].exists)
        app.buttons["miPerfil.continuar"].tap()
        XCTAssertTrue(app.buttons["Cuenta"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Mi perfil"].exists)
    }

    /// R-31 · Desliza la hoja de Cuenta hacia abajo (el gesto del sistema para cerrarla).
    private func cerrarHojaConGesto(_ app: XCUIApplication) {
        let arriba = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
        let abajo = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        arriba.press(forDuration: 0.05, thenDragTo: abajo, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// R-31 (c) · Registro con correo: el enlace abre la sesión → «Sesión iniciada» (Cuenta activada) → cerrar la hoja
    /// con el gesto → sin perfil no se entra a Inicio (CA-7): vuelve el candado.
    func test_CP177f_cerrarCuentaActivadaSinPerfilPideElPerfil() {
        let app = arrancar("registroConCorreo")
        XCTAssertTrue(app.buttons["Cuenta"].waitForExistence(timeout: 10), "sin sesión arranca en Inicio")

        app.abrirEnCalienteConElSistema(URL(string: "rugbyapp://auth-callback?code=escenario")!) // R-50
        XCTAssertTrue(app.staticTexts["activada.saludo"].waitForExistence(timeout: 15), "el enlace lleva a Cuenta activada")

        cerrarHojaConGesto(app)

        XCTAssertTrue(app.navigationBars["¿Cómo participas?"].waitForExistence(timeout: 10), "sin perfil no se entra (CA-7)")
    }

    /// R-31 (a) · Con sesión y sin perfil llega un enlace vencido → Enlace inválido → cerrar la hoja con el gesto → vuelve
    /// el candado, no Inicio (CA-7).
    func test_CP177g_cerrarEnlaceInvalidoSinPerfilPideElPerfil() {
        let app = arrancar("sinPerfil")
        XCTAssertTrue(app.navigationBars["¿Cómo participas?"].waitForExistence(timeout: 10))

        app.abrirEnCalienteConElSistema(URL(string: "rugbyapp://auth-callback?error=access_denied&error_code=otp_expired")!) // R-50
        XCTAssertTrue(app.textFields["enlaceInvalido.correo"].waitForExistence(timeout: 15), "R-6: solo existe en Enlace inválido")

        cerrarHojaConGesto(app)

        XCTAssertTrue(app.navigationBars["¿Cómo participas?"].waitForExistence(timeout: 10), "sin perfil no se entra (CA-7)")
    }

    /// R-37 · Con sesión, aviso pendiente y sin perfil llega un enlace vencido → Enlace inválido → cerrar la hoja con el
    /// gesto → vuelve el aviso de privacidad (como al arrancar), no «¿Cómo participas?».
    func test_CP177h_cerrarEnlaceInvalidoConAvisoPendientePideElAviso() {
        let app = arrancar("avisoPendiente")
        XCTAssertTrue(app.descendants(matching: .any)["aviso.obligatorio"].waitForExistence(timeout: 10))

        app.abrirEnCalienteConElSistema(URL(string: "rugbyapp://auth-callback?error=access_denied&error_code=otp_expired")!) // R-50
        XCTAssertTrue(app.textFields["enlaceInvalido.correo"].waitForExistence(timeout: 15), "R-6: solo existe en Enlace inválido")

        cerrarHojaConGesto(app)

        XCTAssertTrue(app.descendants(matching: .any)["aviso.obligatorio"].waitForExistence(timeout: 10), "primero el aviso")
        XCTAssertFalse(app.navigationBars["¿Cómo participas?"].exists)
    }

    func test_CP177e_cerrarSesionDesdeElPerfilVuelveABienvenida() {
        let app = arrancar("sinPerfil")
        XCTAssertTrue(app.buttons["perfil.cerrarSesion"].waitForExistence(timeout: 10))

        app.buttons["perfil.cerrarSesion"].tap()

        XCTAssertTrue(app.buttons["bienvenida.yaTengoCuenta"].waitForExistence(timeout: 10))
    }
}
