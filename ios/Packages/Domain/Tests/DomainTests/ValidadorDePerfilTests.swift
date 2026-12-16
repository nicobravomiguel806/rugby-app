import XCTest
@testable import Domain

/// C-03 · CP-015, CP-171 (validación del perfil) y CP-172a-b (formato y tamaño de la foto). Reglas de domain-model.md §1.
/// Mismos casos que android/domain/src/test/kotlin/mx/rugbyapp/domain/cuentas/ValidadorDePerfilTest.kt.
final class ValidadorDePerfilTests: XCTestCase {
    private let validador = ValidadorDePerfil()
    private let fotoJpeg = FotoOriginal(bytes: BytesDePrueba.jpeg)

    private func datos(
        nombre: String = "Daniela",
        apellidos: String = "Pérez López",
        tipos: Set<TipoDePerfil> = [.fan],
        foto: FotoOriginal? = nil,
        fecha: FechaCivil? = fechaDeAdulto
    ) -> DatosDePerfil {
        DatosDePerfil(nombre: nombre, apellidos: apellidos, tipos: tipos, foto: foto, fechaDeNacimiento: fecha)
    }

    /// C-05 · El validador necesita el «hoy» de la CDMX; los datos de C-03 llevan una fecha de adulto.
    private func validar(_ d: DatosDePerfil) -> [ErrorDePerfil] { validador.validar(d, hoy: hoyDePrueba) }

    func test_CP015_nombreVacioEsErrorDeValidacion() {
        XCTAssertEqual(validar(datos(nombre: "")), [.nombreInvalido])
    }

    func test_CP171a_soloFanSinFotoEsValido() {
        XCTAssertEqual(validar(datos(tipos: [.fan], foto: nil)), [])
    }

    func test_CP171b_sinTiposEsSinTipos() {
        XCTAssertEqual(validar(datos(tipos: [])), [.sinTipos])
    }

    func test_CP171c_laPrecargaTraeFanMarcadoPorDefecto() {
        let precarga = PrecargarPerfilUseCase().ejecutar(sesion: Sesion(usuarioId: "u-1", correo: "a@b.mx"))
        XCTAssertEqual(precarga.tipos, [.fan])
    }

    func test_CP171d_limitesDeNombreYApellidosPorSeparado() {
        let cincuenta = String(repeating: "a", count: 50)
        let cincuentaYUno = String(repeating: "a", count: 51)
        XCTAssertEqual(validar(datos(nombre: "A", apellidos: "B")), [])
        XCTAssertEqual(validar(datos(nombre: cincuenta, apellidos: cincuenta)), [])
        XCTAssertEqual(validar(datos(nombre: "")), [.nombreInvalido])
        XCTAssertEqual(validar(datos(apellidos: "")), [.apellidosInvalidos])
        XCTAssertEqual(validar(datos(nombre: cincuentaYUno)), [.nombreInvalido])
        XCTAssertEqual(validar(datos(apellidos: cincuentaYUno)), [.apellidosInvalidos])
    }

    func test_CP171e_soloEspaciosCuentaComoVacio() {
        XCTAssertEqual(validar(datos(nombre: "   ", apellidos: "\t \n")), [.nombreInvalido, .apellidosInvalidos])
        XCTAssertEqual(validar(datos(nombre: " " + String(repeating: "a", count: 50) + " ")), [])
    }

    func test_CP171f_cualquierTipoDistintoDeFanSinFotoEsFotoObligatoria() {
        for tipo in TipoDePerfil.allCases where !tipo.esFan {
            XCTAssertEqual(validar(datos(tipos: [tipo])), [.fotoObligatoria], "tipo \(tipo)")
            XCTAssertEqual(validar(datos(tipos: [.fan, tipo])), [.fotoObligatoria], "fan + \(tipo)")
            XCTAssertEqual(validar(datos(tipos: [tipo], foto: fotoJpeg)), [], "\(tipo) con foto")
        }
        XCTAssertEqual(TipoDePerfil.allCases.filter { !$0.esFan }.count, 6)
    }

    func test_CP171g_variosErroresALaVezEnOrdenFijo() {
        XCTAssertEqual(validar(datos(nombre: " ", apellidos: "", tipos: [])),
                       [.nombreInvalido, .apellidosInvalidos, .sinTipos])
        XCTAssertEqual(validar(datos(nombre: "", apellidos: "", tipos: [.jugador])),
                       [.nombreInvalido, .apellidosInvalidos, .fotoObligatoria])
        let gifGrande = FotoOriginal(bytes: BytesDePrueba.gif + [UInt8](repeating: 0, count: ValidadorDePerfil.tamanoMaximoDeFoto))
        XCTAssertEqual(validar(datos(nombre: "", tipos: [.jugador], foto: gifGrande)),
                       [.nombreInvalido, .fotoDemasiadoGrande, .formatoNoAdmitido])
    }

    func test_CP171h_normalizarRecortaEspaciosYConservaLosTipos() {
        let normalizados = validador.normalizar(datos(nombre: "  Daniela ", apellidos: "\tPérez López  ", tipos: [.jugador, .padre]))
        XCTAssertEqual(normalizados, DatosDePerfilNormalizados(nombre: "Daniela", apellidos: "Pérez López", tipos: [.jugador, .padre],
                                                               fechaDeNacimiento: fechaDeAdulto))
    }

    func test_CP171i_seCuentanPuntosDeCodigoIgualQueEnKotlin() {
        XCTAssertEqual(validar(datos(nombre: String(repeating: "Ñ", count: 50))), [])
        XCTAssertEqual(validar(datos(nombre: String(repeating: "Ñ", count: 51))), [.nombreInvalido])
        // «Ñ» descompuesta (N + tilde combinante) son 2 puntos de código.
        XCTAssertEqual(validar(datos(nombre: String(repeating: "N\u{0303}", count: 25))), [])
        XCTAssertEqual(validar(datos(nombre: String(repeating: "N\u{0303}", count: 25) + "a")), [.nombreInvalido])
        // Un emoji fuera del plano básico es 1 punto de código (2 unidades UTF-16 en Kotlin).
        XCTAssertEqual(validar(datos(apellidos: String(repeating: "🏉", count: 50))), [])
        XCTAssertEqual(validar(datos(apellidos: String(repeating: "🏉", count: 51))), [.apellidosInvalidos])
    }

    func test_CP172a_jpegPngYHeicSeAdmitenYGifYWebpNo() {
        XCTAssertEqual(FormatoDeFoto.detectar(BytesDePrueba.jpeg), .jpeg)
        XCTAssertEqual(FormatoDeFoto.detectar(BytesDePrueba.png), .png)
        XCTAssertEqual(FormatoDeFoto.detectar(BytesDePrueba.heic), .heic)
        XCTAssertNil(FormatoDeFoto.detectar(BytesDePrueba.gif))
        XCTAssertNil(FormatoDeFoto.detectar(BytesDePrueba.webp))
        XCTAssertNil(FormatoDeFoto.detectar([]))
        for bytes in [BytesDePrueba.jpeg, BytesDePrueba.png, BytesDePrueba.heic] {
            XCTAssertEqual(validar(datos(tipos: [.jugador], foto: FotoOriginal(bytes: bytes))), [])
        }
        for bytes in [BytesDePrueba.gif, BytesDePrueba.webp] {
            XCTAssertEqual(validar(datos(tipos: [.jugador], foto: FotoOriginal(bytes: bytes))), [.formatoNoAdmitido])
        }
    }

    func test_CP172b_cincoMBExactosSeAdmitenYUnByteMasNo() {
        XCTAssertEqual(ValidadorDePerfil.tamanoMaximoDeFoto, 5_242_880)
        let exacta = FotoOriginal(bytes: BytesDePrueba.jpeg(tamano: 5_242_880))
        let grande = FotoOriginal(bytes: BytesDePrueba.jpeg(tamano: 5_242_881))
        XCTAssertEqual(validar(datos(tipos: [.jugador], foto: exacta)), [])
        XCTAssertEqual(validar(datos(tipos: [.jugador], foto: grande)), [.fotoDemasiadoGrande])
        // También si el único tipo es Fan: la foto es opcional, pero si se elige, cumple las reglas.
        XCTAssertEqual(validar(datos(tipos: [.fan], foto: grande)), [.fotoDemasiadoGrande])
    }

    func test_CP172_laDescripcionDeLaFotoNoImprimeLosBytes() {
        let foto = FotoOriginal(bytes: [0xFF, 0xD8, 0xFF, 0x42])
        XCTAssertEqual(String(describing: foto), "FotoOriginal(formato: jpeg, bytes: 4)")
        XCTAssertEqual(String(describing: FotoProcesada(bytesJpeg: [1, 2, 3])), "FotoProcesada(bytes: 3)")
    }

    func test_CP171_losValoresCrudosDeLosTiposSonLosDelServidor() {
        XCTAssertEqual(TipoDePerfil.ordenParaMostrar.map(\.rawValue),
                       ["fan", "jugador", "entrenador", "manager", "medico", "arbitro", "padre"])
    }

    /// C-03 Fase 2 · La pantalla de datos muestra «Obligatoria» u «Opcional» con la misma regla que valida (CA-5).
    func test_CP171f_laFotoEsObligatoriaSoloConAlgunTipoDistintoDeFan() {
        XCTAssertFalse(ValidadorDePerfil.fotoEsObligatoria(tipos: [.fan]))
        XCTAssertFalse(ValidadorDePerfil.fotoEsObligatoria(tipos: []))
        for tipo in TipoDePerfil.allCases where !tipo.esFan {
            XCTAssertTrue(ValidadorDePerfil.fotoEsObligatoria(tipos: [.fan, tipo]), "\(tipo)")
        }
    }

    // ── C-05 · CP-221, CP-222a y CP-230 ──
    func test_CP222a_sinFechaEsFechaObligatoriaAlFinal() {
        XCTAssertEqual(validar(datos(fecha: nil)), [.fechaObligatoria])
        XCTAssertEqual(validar(datos(nombre: "", tipos: [], fecha: nil)), [.nombreInvalido, .sinTipos, .fechaObligatoria])
    }

    func test_CP221_menorDe13EnElPerfilEsMenorDe13() {
        XCTAssertEqual(validar(datos(fecha: FechaCivil(anio: 2016, mes: 1, dia: 1))), [.menorDe13])
    }

    func test_CP230_unMenorNoPuedeSerMedico() {
        let foto = FotoOriginal(bytes: BytesDePrueba.jpeg)
        XCTAssertEqual(validar(datos(tipos: [.medico], foto: foto, fecha: fechaDeMenor)), [.medicoMenorDeEdad])
        XCTAssertEqual(validar(datos(tipos: [.medico], foto: foto, fecha: nil)), [.fechaObligatoria, .medicoMenorDeEdad])
        XCTAssertEqual(validar(datos(tipos: [.medico], foto: foto, fecha: fechaDeAdulto)), [], "control: un adulto sí")
        XCTAssertEqual(validar(datos(tipos: [.jugador, .padre], foto: foto, fecha: fechaDeMenor)), [], "otros tipos sí")
    }

    func test_CP230_medicoPermitidoSoloConFechaDeAdulto() {
        XCTAssertTrue(validador.medicoPermitido(fechaDeNacimiento: FechaCivil(anio: 2008, mes: 12, dia: 14), hoy: hoyDePrueba))
        XCTAssertFalse(validador.medicoPermitido(fechaDeNacimiento: FechaCivil(anio: 2008, mes: 12, dia: 15), hoy: hoyDePrueba))
        XCTAssertFalse(validador.medicoPermitido(fechaDeNacimiento: nil, hoy: hoyDePrueba))
    }

    func test_CP171b_validarTiposSoloMiraLosTipos() {
        XCTAssertEqual(validador.validarTipos([]), [.sinTipos])
        XCTAssertEqual(validador.validarTipos([.fan]), [])
    }
}
