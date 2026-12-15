import XCTest
@testable import Domain

/// C-05 · CP-225 (traducción en Domain), CP-224 y CP-233 (sin red, servidor, respuesta perdida). Orden de C-05 §3.2.
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/VincularTutorUseCaseTest.kt.
final class VincularTutorUseCaseTests: XCTestCase {
    private let menor = Vinculo(otraPersonaId: "m-1", nombre: "Mateo", apellidos: "Hernández", rol: .soyTutor,
                                estado: .faltaAutorizacion, fechaDeNacimiento: fechaDeMenor)

    func test_CP225a_codigoValidoVincula() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.codigos = ["ABC234": menor]
        let resultado = try await VincularTutorUseCase(repositorio: repositorio).ejecutar(codigoEscrito: " abc-234 ")
        XCTAssertEqual(resultado, .vinculados(menor))
        XCTAssertEqual(repositorio.bitacora.llamadas, ["vincular(ABC234)"], "llega normalizado")
    }

    func test_CP225b_elMenorEscribeElCodigoDelAdulto() async throws {
        let tutor = Vinculo(otraPersonaId: "t-1", nombre: "Laura", apellidos: "Hernández", rol: .soyMenor, estado: .faltaAutorizacion)
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.codigos = ["XYZ987": tutor]
        let resultado = try await VincularTutorUseCase(repositorio: repositorio).ejecutar(codigoEscrito: "xyz987")
        XCTAssertEqual(resultado.vinculo.rol, .soyMenor)
    }

    func test_CP224a_formatoInvalidoNoTocaLaRedNiGastaIntentos() async {
        let repositorio = RepositorioDeTutelaFalso()
        let e = await errorDe { try await VincularTutorUseCase(repositorio: repositorio).ejecutar(codigoEscrito: "AB1") }
        XCTAssertEqual(e as? ErrorDeTutela, .formatoInvalido)
        XCTAssertEqual(repositorio.bitacora.llamadas, [])
    }

    func test_CP225c_aF_losErroresDelServidorLleganTalCual() async {
        for error: ErrorDeTutela in [.codigoInvalido, .demasiadosIntentos, .tutorSinAviso, .limiteDeTutores, .sinFechaDeNacimiento] {
            let repositorio = RepositorioDeTutelaFalso()
            repositorio.errorAlVincular = error
            let e = await errorDe { try await VincularTutorUseCase(repositorio: repositorio).ejecutar(codigoEscrito: "ABC234") }
            XCTAssertEqual(e as? ErrorDeTutela, error)
        }
    }

    func test_CP225c_codigoDesconocidoEsCodigoInvalido() async {
        let e = await errorDe { try await VincularTutorUseCase(repositorio: RepositorioDeTutelaFalso()).ejecutar(codigoEscrito: "ABC234") }
        XCTAssertEqual(e as? ErrorDeTutela, .codigoInvalido)
    }

    func test_CP225g_repetirElMismoCodigoEsYaVinculados() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.codigos = ["ABC234": menor]
        let caso = VincularTutorUseCase(repositorio: repositorio)
        _ = try await caso.ejecutar(codigoEscrito: "ABC234")
        let otra = try await caso.ejecutar(codigoEscrito: "ABC234")
        XCTAssertEqual(otra, .yaVinculados(menor))
    }

    func test_CP233a_sinRedEsSinConexion() async {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.errorAlVincular = .sinConexion
        let e = await errorDe { try await VincularTutorUseCase(repositorio: repositorio).ejecutar(codigoEscrito: "ABC234") }
        XCTAssertEqual(e as? ErrorDeTutela, .sinConexion)
    }

    func test_CP233b_errorDelServidorEsServidor() async {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.errorAlVincular = .servidor
        let e = await errorDe { try await VincularTutorUseCase(repositorio: repositorio).ejecutar(codigoEscrito: "ABC234") }
        XCTAssertEqual(e as? ErrorDeTutela, .servidor)
    }

    func test_CP233c_respuestaPerdidaYReintentoEsYaVinculados() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.codigos = ["ABC234": menor]
        repositorio.errorTrasVincular = .sinConexion
        let caso = VincularTutorUseCase(repositorio: repositorio)
        let e = await errorDe { try await caso.ejecutar(codigoEscrito: "ABC234") }
        XCTAssertEqual(e as? ErrorDeTutela, .sinConexion)
        repositorio.errorTrasVincular = nil
        let resultado = try await caso.ejecutar(codigoEscrito: "ABC234")
        XCTAssertEqual(resultado, .yaVinculados(menor))
    }
}

/// C-05 · CP-224 y CP-233a: generar el código, los vínculos y la foto.
final class CasosDeTutelaTests: XCTestCase {
    func test_CP224c_generarDosVecesDevuelveElMismoCodigo() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        let caso = GenerarCodigoDeVinculoUseCase(repositorio: repositorio)
        let primero = try await caso.ejecutar()
        let segundo = try await caso.ejecutar()
        XCTAssertEqual(primero, segundo)
    }

    func test_CP233a_generarSinRedEsSinConexion() async {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.errorAlGenerar = .sinConexion
        let e = await errorDe { try await GenerarCodigoDeVinculoUseCase(repositorio: repositorio).ejecutar() }
        XCTAssertEqual(e as? ErrorDeTutela, .sinConexion)
    }

    func test_CP229_misVinculosDevuelveLosDelServidor() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        let terminado = Vinculo(otraPersonaId: "m-1", nombre: "", apellidos: "", rol: .soyTutor, estado: .terminado)
        repositorio.vinculos = [terminado]
        let vinculos = try await ObtenerMisVinculosUseCase(repositorio: repositorio).ejecutar()
        XCTAssertEqual(vinculos, [terminado])
    }

    func test_CP232_aprobarFotoLlegaAlServidor() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        try await AprobarFotoDelMenorUseCase(repositorio: repositorio).ejecutar(menorId: "m-1", ruta: "m-1/a.jpg")
        XCTAssertEqual(repositorio.fotosAprobadas, ["m-1"])
        repositorio.errorAlAprobarFoto = .noEresTutor
        let e = await errorDe { try await AprobarFotoDelMenorUseCase(repositorio: repositorio).ejecutar(menorId: "m-2", ruta: "m-2/a.jpg") }
        XCTAssertEqual(e as? ErrorDeTutela, .noEresTutor)
    }

    /// H-1 (C-05 §6): el servidor solo aprueba la foto que el tutor vio; si el menor la cambió, `fotoCambio`.
    func test_CP232g_aprobarFotoMandaLaRutaQueVioElTutor() async throws {
        let repositorio = RepositorioDeTutelaFalso()
        repositorio.rutasDeFoto = ["m-1": "m-1/b.jpg"]
        let e = await errorDe { try await AprobarFotoDelMenorUseCase(repositorio: repositorio).ejecutar(menorId: "m-1", ruta: "m-1/a.jpg") }
        XCTAssertEqual(e as? ErrorDeTutela, .fotoCambio)
        XCTAssertEqual(repositorio.fotosAprobadas, [])
        try await AprobarFotoDelMenorUseCase(repositorio: repositorio).ejecutar(menorId: "m-1", ruta: "m-1/b.jpg")
        XCTAssertEqual(repositorio.fotosAprobadas, ["m-1"])
        XCTAssertEqual(repositorio.bitacora.llamadas, ["aprobarFoto(m-1,m-1/a.jpg)", "aprobarFoto(m-1,m-1/b.jpg)"])
    }

    /// H-1: «Perfil del menor» lee la foto actual (su ruta y sus bytes) con la RLS de siempre, antes de «Aprobar foto».
    func test_CP232f_leerLaFotoDelMenorDevuelveSuRutaYSusBytes() async {
        let repositorio = RepositorioDeTutelaFalso()
        let lector = LectorDeFotoFalso(bytes: ["m-1/a.jpg": [0xFF, 0xD8]])
        let leer = LeerFotoDelMenorUseCase(repositorio: repositorio, leerFoto: LeerFotoDePerfilUseCase(lector: lector))

        let sinFoto = await leer.ejecutar(menorId: "m-1")
        XCTAssertNil(sinFoto, "el menor no tiene foto")

        repositorio.rutasDeFoto = ["m-1": "m-1/a.jpg"]
        let foto = await leer.ejecutar(menorId: "m-1")
        XCTAssertEqual(foto, FotoDelMenor(ruta: "m-1/a.jpg", bytes: [0xFF, 0xD8]))

        repositorio.rutasDeFoto = ["m-1": "m-1/b.jpg"]
        let sinBytes = await leer.ejecutar(menorId: "m-1")
        XCTAssertNil(sinBytes, "sin los bytes no hay nada que el tutor pueda ver ni aprobar")

        repositorio.errorAlLeerRuta = .sinConexion
        let sinRed = await leer.ejecutar(menorId: "m-1")
        XCTAssertNil(sinRed)
    }
}
