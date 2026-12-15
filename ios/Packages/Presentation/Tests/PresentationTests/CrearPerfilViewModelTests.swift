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
            crear: CrearPerfilUseCase(validador: ValidadorDePerfil(), procesador: ProcesadorFalso(), repositorio: perfil, marca: MarcaFalsa(),
                                      reloj: RelojFijo()),
            descargarPrecarga: DescargarFotoDePrecargaUseCase(descargador: descargador),
            precarga: precarga,
            reloj: RelojFijo()
        )
        modelo.tipos = tipos
        modelo.elegirFecha(anio: 1990, mes: 5, dia: 10) // C-05 · adulto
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

        let esperado = Perfil(usuarioId: "u-1", nombre: "Daniela", apellidos: "Pérez", tipos: [.jugador, .padre], rutaDeFoto: "u-1/foto.jpg",
                              fechaDeNacimiento: FechaCivil(anio: 1990, mes: 5, dia: 10))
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

    // MARK: - C-05 · Fecha de nacimiento al crear el perfil (CP-222b, CP-230, CP-235b-c)

    func test_CP222b_sinFechaNoSeGuardaYSeMuestraFechaObligatoria() async {
        let perfil = PerfilFalso()
        let modelo = CrearPerfilViewModel(
            crear: CrearPerfilUseCase(validador: ValidadorDePerfil(), procesador: ProcesadorFalso(), repositorio: perfil, marca: MarcaFalsa(),
                                      reloj: RelojFijo()),
            descargarPrecarga: DescargarFotoDePrecargaUseCase(descargador: DescargadorFalso()),
            precarga: DatosDePerfilPrecargados(nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], urlDeFoto: nil),
            reloj: RelojFijo()
        )

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .editando(errores: [.fechaObligatoria]))
        XCTAssertEqual(perfil.creados, [])
    }

    /// R-1: la fecha propuesta sale del reloj de la CDMX inyectado.
    func test_CP235d_laFechaPropuestaUsaElHoyDeLaCDMX() {
        let modelo = CrearPerfilViewModel(
            crear: CrearPerfilUseCase(validador: ValidadorDePerfil(), procesador: ProcesadorFalso(), repositorio: PerfilFalso(), marca: MarcaFalsa(),
                                      reloj: RelojFijo()),
            descargarPrecarga: DescargarFotoDePrecargaUseCase(descargador: DescargadorFalso()),
            precarga: DatosDePerfilPrecargados(nombre: "Ana", apellidos: "Ruiz", tipos: [.fan], urlDeFoto: nil),
            reloj: RelojFijo(hoy: FechaCivil(anio: 2026, mes: 12, dia: 14))
        )

        XCTAssertEqual(modelo.fechaPropuesta, FechaCivil(anio: 2008, mes: 12, dia: 14))
    }

    func test_CP235c_conMenosDe13SeMuestraElMensajeDeC10() async {
        let modelo = vm(tipos: [.fan])
        modelo.elegirFecha(anio: 2014, mes: 1, dia: 1)

        await modelo.guardar()

        XCTAssertTrue(modelo.esMenorDe13)
        XCTAssertEqual(TextosDePerfil.mensaje(de: .menorDe13), "Si tienes menos de 13 años, tu mamá, papá o tutor creará tu perfil (próximamente)")
    }

    func test_CP230_conUnaFechaDeMenorMedicoSeDesactivaYSePuedeQuitar() async {
        let perfil = PerfilFalso()
        let modelo = vm(perfil, tipos: [.fan, .medico])
        modelo.elegirFoto(FotosDePrueba.jpeg)
        modelo.elegirFecha(anio: 2011, mes: 6, dia: 1)
        XCTAssertFalse(modelo.medicoPermitido)

        await modelo.guardar()
        XCTAssertEqual(modelo.estado, .editando(errores: [.medicoMenorDeEdad]))

        modelo.quitarMedico()
        await modelo.guardar()

        XCTAssertEqual(perfil.creados.first?.tipos, [.fan], "sin Médico")
        XCTAssertEqual(perfil.creados.first?.fechaDeNacimiento, FechaCivil(anio: 2011, mes: 6, dia: 1))
    }

    /// R-4 · «Médico · Solo para mayores de 18» con «Quitar Médico» solo con una fecha elegida que da menor (o con el error
    /// `medicoMenorDeEdad`), no mientras no hay fecha.
    func test_CP230b_elAvisoDeMedicoSoloApareceConUnaFechaDeMenor() {
        let modelo = CrearPerfilViewModel(
            crear: CrearPerfilUseCase(validador: ValidadorDePerfil(), procesador: ProcesadorFalso(), repositorio: PerfilFalso(), marca: MarcaFalsa(),
                                      reloj: RelojFijo()),
            descargarPrecarga: DescargarFotoDePrecargaUseCase(descargador: DescargadorFalso()),
            precarga: DatosDePerfilPrecargados(nombre: "Ana", apellidos: "Ruiz", tipos: [.fan, .medico], urlDeFoto: nil),
            reloj: RelojFijo()
        )
        XCTAssertFalse(modelo.muestraAvisoDeMedicoSoloAdultos, "sin fecha no hay aviso")

        modelo.elegirFecha(anio: 1990, mes: 5, dia: 10)
        XCTAssertFalse(modelo.muestraAvisoDeMedicoSoloAdultos, "adulto")

        modelo.elegirFecha(anio: 2011, mes: 6, dia: 1)
        XCTAssertTrue(modelo.muestraAvisoDeMedicoSoloAdultos, "menor")

        modelo.quitarMedico()
        XCTAssertFalse(modelo.muestraAvisoDeMedicoSoloAdultos, "sin Médico")
    }

    func test_CP230b_conElErrorMedicoMenorDeEdadSeMuestraElAviso() async {
        let modelo = vm(tipos: [.fan, .medico])
        modelo.elegirFoto(FotosDePrueba.jpeg)
        modelo.elegirFecha(anio: 2011, mes: 6, dia: 1)

        await modelo.guardar()

        XCTAssertEqual(modelo.estado, .editando(errores: [.medicoMenorDeEdad]))
        XCTAssertTrue(modelo.muestraAvisoDeMedicoSoloAdultos)
    }

    func test_CP235d_miPerfilDelAdultoMuestraVincularAMiHijoYElDelMenorVincularAMiTutor() async {
        let adulto = MiPerfilViewModel(
            perfil: Perfil(usuarioId: "u-1", nombre: "Laura", apellidos: "Pérez", tipos: [.padre], rutaDeFoto: nil,
                           fechaDeNacimiento: FechaCivil(anio: 1990, mes: 5, dia: 10)),
            leerFoto: LeerFotoDePerfilUseCase(lector: PerfilFalso()), reloj: RelojFijo())
        let tutela = TutelaFalsa()
        let perfilDelMenor = PerfilFalso()
        perfilDelMenor.existente = Perfil(usuarioId: "m-1", nombre: "Mateo", apellidos: "Ruiz", tipos: [.fan], rutaDeFoto: nil,
                                          fechaDeNacimiento: FechaCivil(anio: 2011, mes: 6, dia: 1))
        let menor = MiPerfilViewModel(
            perfil: perfilDelMenor.existente!, leerFoto: LeerFotoDePerfilUseCase(lector: PerfilFalso()), reloj: RelojFijo(),
            obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase(perfil: perfilDelMenor, tutela: tutela, reloj: RelojFijo()))

        await menor.cargarEstadoDelMenor()

        XCTAssertEqual(adulto.filaDeVincular, "Vincular a mi hijo")
        XCTAssertEqual(menor.filaDeVincular, "Vincular a mi tutor")
        XCTAssertEqual(menor.avisoDelMenor, "Funcionas como Fan hasta que tu mamá, papá o tutor se vincule y te autorice", "CP-234d")
        XCTAssertNil(adulto.avisoDelMenor)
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
