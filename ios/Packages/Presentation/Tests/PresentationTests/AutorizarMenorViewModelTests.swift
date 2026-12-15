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
                                corregirFecha: CorregirFechaDelMenorUseCase(validador: ValidadorDeFechaDeNacimiento(), repositorio: tutela,
                                                                            reloj: RelojFijo()),
                                reloj: RelojFijo())
    }

    func test_CP017_laEdadSeCalculaConElHoyDeLaCDMX() {
        XCTAssertEqual(vm(TutelaFalsa()).edad, "15 años")
    }

    func test_CP232_aprobarFoto() async {
        let tutela = TutelaFalsa()
        let modelo = vm(tutela)

        await modelo.aprobarLaFoto()

        XCTAssertEqual(tutela.llamadas, ["aprobarFoto"])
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
