import XCTest
import Domain
@testable import Presentation

/// C-03 · «Crea tu perfil» y «Mi perfil» (CA-4, CA-5, CA-8, CA-9). Espejo de
/// android/presentation/src/test/kotlin/mx/rugbyapp/presentation/cuentas/CrearPerfilViewModelTest.kt.
@MainActor
final class CrearPerfilViewModelTests: XCTestCase {
    private func vm(_ perfil: PerfilFalso = PerfilFalso(), descargador: DescargadorFalso = DescargadorFalso(),
                    precarga: DatosDePerfilPrecargados = DatosDePerfilPrecargados(nombre: "Daniela", apellidos: "Pérez",
                                                                                 tipos: [.fan], urlDeFoto: nil),
                    tipos: Set<TipoDePerfil> = [.jugador, .padre]) -> CrearPerfilViewModel {
        let modelo = CrearPerfilViewModel(
            crear: CrearPerfilUseCase(validador: ValidadorDePerfil(), procesador: ProcesadorFalso(), repositorio: perfil, marca: MarcaFalsa()),
            descargarPrecarga: DescargarFotoDePrecargaUseCase(descargador: descargador),
            precarga: precarga
        )
        modelo.tipos = tipos
        return modelo
    }

    func test_CP171c_laPrecargaLlenaNombreApellidosYLaFotoDeGoogle() async {
        let descargador = DescargadorFalso()
        descargador.foto = FotoOriginal(bytes: FotosDePrueba.jpeg)
        let modelo = vm(descargador: descargador, precarga: DatosDePerfilPrecargados(
            nombre: "Daniela", apellidos: "Pérez López", tipos: [.fan], urlDeFoto: "https://lh3.googleusercontent.com/a/x"))

        await modelo.cargarFotoDePrecarga()

        XCTAssertEqual(modelo.nombre, "Daniela")
        XCTAssertEqual(modelo.apellidos, "Pérez López")
        XCTAssertEqual(modelo.foto, FotoOriginal(bytes: FotosDePrueba.jpeg))
    }

    func test_CP171c_sinRedLaFotoDeLaPrecargaQuedaVacia() async {
        let modelo = vm(precarga: DatosDePerfilPrecargados(nombre: "", apellidos: "", tipos: [.fan], urlDeFoto: "https://lh3.googleusercontent.com/a/x"))

        await modelo.cargarFotoDePrecarga()

        XCTAssertNil(modelo.foto)
    }

    func test_CP171f_laFotoEsObligatoriaSegunLosTipos() {
        let modelo = vm(tipos: [.fan])
        XCTAssertFalse(modelo.fotoEsObligatoria)
        modelo.tipos = [.fan, .arbitro]
        XCTAssertTrue(modelo.fotoEsObligatoria)
    }

    func test_CP015_nombreVacioQuedaEnElFormularioSinUsarLaRed() async {
        let perfil = PerfilFalso()
        let modelo = vm(perfil, tipos: [.fan])
        modelo.nombre = "  "

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .editando(errores: [.nombreInvalido]))
        XCTAssertEqual(perfil.creados, [])
    }

    func test_CP014_guardarCreaElPerfilConJugadorYPadre() async {
        let perfil = PerfilFalso()
        let modelo = vm(perfil)
        modelo.elegirFoto(FotosDePrueba.jpeg)

        await modelo.guardar()

        let esperado = Perfil(usuarioId: "u-1", nombre: "Daniela", apellidos: "Pérez", tipos: [.jugador, .padre], rutaDeFoto: "u-1/foto.jpg")
        XCTAssertEqual(modelo.estado, .guardado(esperado))
    }

    func test_CP173_sinRedMuestraReintentarYConservaLoLlenado() async {
        let perfil = PerfilFalso()
        perfil.error = .sinConexion
        let modelo = vm(perfil)
        modelo.elegirFoto(FotosDePrueba.jpeg)

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .error(.sinConexion))
        XCTAssertEqual(TextosDePerfil.mensaje(de: .sinConexion), "No pudimos crear tu perfil. Revisa tu conexión")
        XCTAssertEqual(modelo.nombre, "Daniela")
        XCTAssertNotNil(modelo.foto, "la foto sigue en memoria")

        perfil.error = nil
        await modelo.reintentar()

        guard case .guardado = modelo.estado else { return XCTFail("\(modelo.estado)") }
    }

    func test_CP174a_siYaExistiaMuestraElPerfilExistente() async {
        let perfil = PerfilFalso()
        let existente = Perfil(usuarioId: "u-1", nombre: "Otro", apellidos: "Dispositivo", tipos: [.fan], rutaDeFoto: nil)
        perfil.existente = existente
        let modelo = vm(perfil, tipos: [.fan])

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .guardado(existente))
        XCTAssertEqual(perfil.creados, [])
    }

    func test_CP178_miPerfilMuestraNombreTiposEnOrdenYLaFotoConLaSesion() async {
        let perfil = Perfil(usuarioId: "u-1", nombre: "Daniela", apellidos: "Pérez", tipos: [.padre, .jugador], rutaDeFoto: "u-1/f.jpg")
        let modelo = MiPerfilViewModel(perfil: perfil, leerFoto: LeerFotoDePerfilUseCase(lector: PerfilFalso()))

        await modelo.cargarFoto()

        XCTAssertEqual(modelo.nombreCompleto, "Daniela Pérez")
        XCTAssertEqual(modelo.tipos, [.jugador, .padre])
        XCTAssertEqual(modelo.foto, [0xFF, 0xD8, 0xFF])
    }
}
