import XCTest
@testable import Domain

/// C-03 Fase 2 · Fotos fuera de la creación: la precarga de Google (§3.6: sin red el campo queda vacío y no bloquea) y la
/// foto de «Mi perfil» (se descarga con la sesión, CA-6). Mismos casos que
/// android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/FotosDePerfilUseCaseTest.kt.
final class FotosDePerfilUseCaseTests: XCTestCase {
    private final class DescargadorFalso: DescargadorDeFotoDePrecarga, @unchecked Sendable {
        var resultado: Result<FotoOriginal, ErrorDePerfil>
        private(set) var urls: [String] = []
        init(_ resultado: Result<FotoOriginal, ErrorDePerfil>) { self.resultado = resultado }
        func descargar(url: String) async throws -> FotoOriginal {
            urls.append(url)
            return try resultado.get()
        }
    }

    private final class LectorFalso: LectorDeFotoDePerfil, @unchecked Sendable {
        var resultado: Result<[UInt8], ErrorDePerfil>
        private(set) var rutas: [String] = []
        init(_ resultado: Result<[UInt8], ErrorDePerfil>) { self.resultado = resultado }
        func leer(ruta: String) async throws -> [UInt8] {
            rutas.append(ruta)
            return try resultado.get()
        }
    }

    func test_CP171c_laFotoDeLaPrecargaSeDescargaComoFotoOriginal() async {
        let foto = FotoOriginal(bytes: BytesDePrueba.jpeg)
        let descargador = DescargadorFalso(.success(foto))

        let resultado = await DescargarFotoDePrecargaUseCase(descargador: descargador).ejecutar(url: "https://lh3.googleusercontent.com/a/x")

        XCTAssertEqual(resultado, foto)
        XCTAssertEqual(descargador.urls, ["https://lh3.googleusercontent.com/a/x"])
    }

    func test_CP171c_sinURLNoDescargaNada() async {
        let descargador = DescargadorFalso(.failure(.desconocido))

        let resultado = await DescargarFotoDePrecargaUseCase(descargador: descargador).ejecutar(url: nil)

        XCTAssertNil(resultado)
        XCTAssertEqual(descargador.urls, [])
    }

    func test_CP171c_sinRedLaPrecargaQuedaVaciaYNoBloquea() async {
        let resultado = await DescargarFotoDePrecargaUseCase(descargador: DescargadorFalso(.failure(.sinConexion)))
            .ejecutar(url: "https://lh3.googleusercontent.com/a/x")

        XCTAssertNil(resultado)
    }

    func test_CP178_laFotoDeMiPerfilSeLeeConSuRuta() async {
        let lector = LectorFalso(.success([1, 2, 3]))

        let bytes = await LeerFotoDePerfilUseCase(lector: lector).ejecutar(ruta: "u-1/foto-1.jpg")

        XCTAssertEqual(bytes, [1, 2, 3])
        XCTAssertEqual(lector.rutas, ["u-1/foto-1.jpg"])
    }

    func test_CP178_sinRedMiPerfilSeMuestraSinFoto() async {
        let bytes = await LeerFotoDePerfilUseCase(lector: LectorFalso(.failure(.sinConexion))).ejecutar(ruta: "u-1/foto-1.jpg")

        XCTAssertNil(bytes)
    }
}
