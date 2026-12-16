import XCTest
import Domain
@testable import Presentation

/// C-05 · «Vincular» (CP-234a, CP-234c, CP-225, CP-233). Espejo de
/// android/presentation/src/test/kotlin/mx/rugbyapp/presentation/cuentas/VincularViewModelTest.kt.
@MainActor
final class VincularViewModelTests: XCTestCase {
    func test_CP234a_dobleToqueEnVincularMandaUnaSolaLlamada() async {
        let tutela = TutelaFalsa()
        tutela.pausa = .milliseconds(50)
        let vm = VincularViewModel(vincular: VincularTutorUseCase(repositorio: tutela))
        vm.codigo = "k7m-2qx"

        async let primero: Void = vm.enviar()
        async let segundo: Void = vm.enviar()
        _ = await (primero, segundo)

        XCTAssertEqual(tutela.llamadas, ["vincular"])
        XCTAssertEqual(tutela.codigosRecibidos, ["K7M2QX"], "normalizado antes de la red")
        XCTAssertEqual(vm.estado, .vinculado(.vinculados(TutelaFalsa.menor)))
    }

    func test_CP234c_reintentarConservaElCodigoEscrito() async {
        let tutela = TutelaFalsa()
        tutela.error = .sinConexion
        let vm = VincularViewModel(vincular: VincularTutorUseCase(repositorio: tutela))
        vm.codigo = "K7M2QX"

        await vm.enviar()

        XCTAssertEqual(vm.estado, .error(.sinConexion))
        XCTAssertEqual(TextosDeTutela.mensaje(de: .sinConexion), "No pudimos completar la vinculación. Revisa tu conexión")
        XCTAssertEqual(vm.codigo, "K7M2QX")

        tutela.error = nil
        await vm.reintentar()

        XCTAssertEqual(tutela.codigosRecibidos, ["K7M2QX", "K7M2QX"], "el mismo código")
        XCTAssertEqual(vm.estado, .vinculado(.vinculados(TutelaFalsa.menor)))
    }

    func test_CP225c_codigoConFormatoInvalidoNoUsaLaRed() async {
        let tutela = TutelaFalsa()
        let vm = VincularViewModel(vincular: VincularTutorUseCase(repositorio: tutela))
        vm.codigo = "ABC"

        await vm.enviar()

        XCTAssertEqual(vm.estado, .error(.formatoInvalido))
        XCTAssertEqual(tutela.llamadas, [])
        tutela.error = .codigoInvalido
        vm.codigo = "ZZZZZZ"
        await vm.enviar()
        XCTAssertEqual(TextosDeTutela.mensaje(de: .codigoInvalido), "Código inválido o vencido")
        XCTAssertEqual(vm.estado, .error(.codigoInvalido))
    }
}

/// C-05 · «Mis vínculos» (CP-017, CP-229, CP-234d).
@MainActor
final class MisVinculosViewModelTests: XCTestCase {
    func test_CP017_losTextosDeCadaVinculoSegunRolYEstado() async {
        let tutela = TutelaFalsa()
        tutela.vinculos = [
            TutelaFalsa.menor,
            Vinculo(otraPersonaId: "m-2", nombre: "", apellidos: "", rol: .soyTutor, estado: .terminado),
            Vinculo(otraPersonaId: "t-1", nombre: "Laura", apellidos: "Pérez", rol: .soyMenor, estado: .faltaAutorizacion)
        ]
        let vm = MisVinculosViewModel(obtener: ObtenerMisVinculosUseCase(repositorio: tutela),
                                      obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase(perfil: PerfilFalso(), tutela: tutela, reloj: RelojFijo()),
                                      esAdulto: true)

        await vm.cargar()

        XCTAssertEqual(vm.vinculos.map(vm.descripcion(de:)), [
            "Mateo Ruiz · Falta tu autorización",
            "Cumplió 18 años y ya administra su cuenta",
            "Esperando la autorización de Laura Pérez"
        ])
        XCTAssertEqual(vm.vinculos.map(vm.sePuedeAbrir), [true, false, false])
        XCTAssertEqual(vm.titulo, "Vincular a mi hijo")
        XCTAssertNil(vm.avisoDelMenor)
    }

    func test_CP234d_elMenorSinTutorVeQueFuncionaComoFan() async {
        let tutela = TutelaFalsa()
        let perfil = PerfilFalso()
        perfil.existente = Perfil(usuarioId: "m-1", nombre: "Mateo", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil,
                                  fechaDeNacimiento: FechaCivil(anio: 2011, mes: 6, dia: 1))
        let vm = MisVinculosViewModel(obtener: ObtenerMisVinculosUseCase(repositorio: tutela),
                                      obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase(perfil: perfil, tutela: tutela, reloj: RelojFijo()),
                                      esAdulto: false)

        await vm.cargar()

        XCTAssertEqual(vm.avisoDelMenor, "Funcionas como Fan hasta que tu mamá, papá o tutor se vincule y te autorice")
        XCTAssertEqual(vm.titulo, "Vincular a mi tutor")
    }

    func test_CP233a_sinRedMuestraElError() async {
        let tutela = TutelaFalsa()
        tutela.error = .sinConexion
        let vm = MisVinculosViewModel(obtener: ObtenerMisVinculosUseCase(repositorio: tutela),
                                      obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase(perfil: PerfilFalso(), tutela: tutela, reloj: RelojFijo()),
                                      esAdulto: true)

        await vm.cargar()

        XCTAssertEqual(vm.estado, .error(.sinConexion))
    }
}
