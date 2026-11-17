import XCTest
@testable import Domain

/// C-03 · Precarga del perfil (CA-2, CA-4, P-5) y CP-171c. Regla «Nombre y apellidos del perfil» de domain-model.md §1.
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/PrecargarPerfilUseCaseTest.kt.
final class PrecargarPerfilUseCaseTests: XCTestCase {
    private let precargar = PrecargarPerfilUseCase()

    func test_CP171c_googleConNombreYApellidosPorSeparadoYFoto() {
        let sesion = Sesion(usuarioId: "u-1", correo: "a@b.mx", nombre: "Daniela Pérez López", nombreDePila: "Daniela",
                            apellidos: "Pérez López", urlDeFoto: "https://lh3.googleusercontent.com/a/foto")
        XCTAssertEqual(precargar.ejecutar(sesion: sesion),
                       DatosDePerfilPrecargados(nombre: "Daniela", apellidos: "Pérez López", tipos: [.fan],
                                                urlDeFoto: "https://lh3.googleusercontent.com/a/foto"))
    }

    func test_CP171c_soloElNombreCompletoVaEnteroANombreSinPartirlo() {
        let sesion = Sesion(usuarioId: "u-1", correo: "a@b.mx", nombre: " María José de la Cruz ")
        XCTAssertEqual(precargar.ejecutar(sesion: sesion),
                       DatosDePerfilPrecargados(nombre: "María José de la Cruz", apellidos: "", tipos: [.fan], urlDeFoto: nil))
    }

    func test_CP171c_soloNombreDePilaDejaApellidosVacio() {
        let sesion = Sesion(usuarioId: "u-1", correo: nil, nombre: "Daniela", nombreDePila: "Daniela")
        XCTAssertEqual(precargar.ejecutar(sesion: sesion).nombre, "Daniela")
        XCTAssertEqual(precargar.ejecutar(sesion: sesion).apellidos, "")
    }

    func test_CP171c_sinNombreQuedaVacioYFanMarcado() {
        let precarga = precargar.ejecutar(sesion: Sesion(usuarioId: "u-1", correo: "a@b.mx"))
        XCTAssertEqual(precarga, DatosDePerfilPrecargados(nombre: "", apellidos: "", tipos: [.fan], urlDeFoto: nil))
    }
}
