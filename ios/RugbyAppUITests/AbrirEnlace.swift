import XCTest

extension XCUIApplication {
    /// C-03 · R-50: abre un enlace con el sistema **en caliente** (la app ya está lanzada con su escenario), como cuando
    /// se toca en el correo. En iOS 17.5 (CI) `XCUIApplication.open(_:)` no le entrega la URL a la app
    /// (`connectionOptions: urls=0`), el mismo caso de CP-169 (opción a del PO, `EnlaceInvalidoUITests`). Si SpringBoard
    /// pide confirmar «¿Abrir en …?», se acepta; si no aparece, se sigue. Al final se vuelve a activar la app.
    /// No lanza ni cierra la app: el escenario va en el entorno de lanzamiento y se perdería.
    func abrirEnCalienteConElSistema(_ url: URL) {
        XCUIDevice.shared.system.open(url)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let abrir = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Open", "Abrir"])).firstMatch
        if abrir.waitForExistence(timeout: 3) {
            abrir.tap()
        }
        if state != .runningForeground {
            activate()
        }
    }
}
