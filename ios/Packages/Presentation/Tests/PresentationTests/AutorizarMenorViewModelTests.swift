import XCTest
import Domain
@testable import Presentation

/// C-05 · «Autoriza a <nombre>» y «Perfil del menor» (CP-227, CP-231, CP-232, CP-234a). Espejo de
/// android/presentation/src/test/kotlin/mx/rugbyapp/presentation/cuentas/AutorizarMenorViewModelTest.kt.
@MainActor
final class AutorizarMenorViewModelTests: XCTestCase {
    func test_CP234a_dobleToqueEnAutorizarMandaUnaSolaLlamada() async {
        let tutela = TutelaFalsa()
        tutela.pausa = .milliseconds(50)
        let vm = AutorizarMenorViewModel(menor: TutelaFalsa.menor, autorizar: AutorizarMenorUseCase(repositorio: tutela))

        async let primero: Void = vm.aceptar()
        async let segundo: Void = vm.aceptar()
        _ = await (primero, segundo)

        XCTAssertEqual(tutela.llamadas, ["autorizar"])
        XCTAssertEqual(vm.estado, .autorizado)
        XCTAssertEqual(vm.titulo, "Autoriza a Mateo")
        XCTAssertEqual(vm.boton, "Acepto en nombre de Mateo")
    }

    func test_CP227a_unNoTutorVeElError() async {
        let tutela = TutelaFalsa()
        tutela.error = .noEresTutor
        let vm = AutorizarMenorViewModel(menor: TutelaFalsa.menor, autorizar: AutorizarMenorUseCase(repositorio: tutela))

        await vm.aceptar()

        XCTAssertEqual(vm.estado, .error(.noEresTutor))
    }
}

@MainActor
final class PerfilDelMenorViewModelTests: XCTestCase {
    private func vm(_ tutela: TutelaFalsa) -> PerfilDelMenorViewModel {
        PerfilDelMenorViewModel(menor: TutelaFalsa.menor, aprobarFoto: AprobarFotoDelMenorUseCase(repositorio: tutela),
                                leerFoto: LeerFotoDelMenorUseCase(repositorio: tutela, leerFoto: LeerFotoDePerfilUseCase(lector: PerfilFalso())),
                                corregirFecha: CorregirFechaDelMenorUseCase(validador: ValidadorDeFechaDeNacimiento(), repositorio: tutela,
                                                                            reloj: RelojFijo()),
                                reloj: RelojFijo())
    }

    func test_CP017_laEdadSeCalculaConElHoyDeLaCDMX() {
        XCTAssertEqual(vm(TutelaFalsa()).edad, "15 años")
    }

    /// R-1: al corregir la fecha, la propuesta sale del reloj de la CDMX inyectado.
    func test_CP235d_laFechaPropuestaUsaElHoyDeLaCDMX() {
        XCTAssertEqual(vm(TutelaFalsa()).fechaPropuesta, FechaCivil(anio: 2008, mes: 12, dia: 14))
    }

    func test_CP232_aprobarFoto() async {
        let tutela = TutelaFalsa()
        let modelo = vm(tutela)

        await modelo.cargarFoto()
        await modelo.aprobarLaFoto()

        XCTAssertEqual(tutela.llamadas, ["aprobarFoto"])
        XCTAssertEqual(tutela.rutasAprobadas, ["m-1/a.jpg"], "manda la ruta de la foto que se mostró (H-1)")
        XCTAssertEqual(modelo.accion, .fotoAprobada)
    }

    /// H-1 (C-05 §6): el tutor ve la foto antes de aprobarla; sin foto a la vista no hay nada que aprobar.
    func test_CP232f_laFotoSeMuestraAntesDeAprobarYSinFotoNoSeAprueba() async {
        let tutela = TutelaFalsa()
        let modelo = vm(tutela)

        XCTAssertFalse(modelo.puedeAprobarFoto)
        await modelo.aprobarLaFoto()
        XCTAssertEqual(tutela.llamadas, [], "sin foto a la vista no se llama al servidor")

        await modelo.cargarFoto()
        XCTAssertEqual(modelo.foto, FotoDelMenor(ruta: "m-1/a.jpg", bytes: [0xFF, 0xD8, 0xFF]))
        XCTAssertTrue(modelo.puedeAprobarFoto)

        let sinFoto = TutelaFalsa()
        sinFoto.rutaDeFoto = nil
        let otro = vm(sinFoto)
        await otro.cargarFoto()
        XCTAssertNil(otro.foto)
        XCTAssertFalse(otro.puedeAprobarFoto)
    }

    /// H-1: si el menor cambió la foto mientras el tutor veía la anterior, no se aprueba; se avisa y se muestra la nueva.
    func test_CP232h_siLaFotoCambioSeAvisaYSeRecarga() async {
        let tutela = TutelaFalsa()
        let modelo = vm(tutela)
        await modelo.cargarFoto()

        tutela.rutaDeFoto = "m-1/b.jpg"
        await modelo.aprobarLaFoto()

        XCTAssertEqual(modelo.accion, .error(.fotoCambio))
        XCTAssertEqual(TextosDeTutela.mensaje(de: .fotoCambio), "La foto cambió. Revisa la nueva antes de aprobarla")
        XCTAssertEqual(tutela.rutasAprobadas, [])
        XCTAssertEqual(modelo.foto?.ruta, "m-1/b.jpg", "se recarga la foto nueva")

        await modelo.aprobarLaFoto()
        XCTAssertEqual(tutela.rutasAprobadas, ["m-1/b.jpg"])
        XCTAssertEqual(modelo.accion, .fotoAprobada)
    }

    func test_CP231_corregirLaFechaConMenosDe13NoUsaLaRedYSiLoHaceAdultoTerminaLaTutela() async {
        let tutela = TutelaFalsa()
        let modelo = vm(tutela)

        await modelo.corregir(a: FechaCivil(anio: 2015, mes: 1, dia: 1))
        XCTAssertEqual(modelo.accion, .errorDeFecha(.menorDe13))
        XCTAssertEqual(tutela.llamadas, [])

        XCTAssertTrue(modelo.terminaLaTutela(con: FechaCivil(anio: 2008, mes: 12, dia: 14)), "P-8: pide confirmar")
        await modelo.corregir(a: FechaCivil(anio: 2008, mes: 12, dia: 14))
        XCTAssertEqual(modelo.accion, .tutelaTerminada)
        XCTAssertEqual(modelo.menor.estado, .terminado)
    }
}
