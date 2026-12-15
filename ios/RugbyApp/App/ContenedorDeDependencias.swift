import Foundation
import Domain
import Data
import Presentation

/// Raíz de composición (ADR 0005): el único lugar que conoce Data y Presentation a la vez.
/// Inyección manual por constructor: Data → caso de uso → ViewModel. Espejo en Android: app/di/.
/// SP-04: `@MainActor` porque guarda el AccesoViewModel (una sola sesión para toda la app).
/// C-01: también el AvisoDePrivacidadViewModel y la URL del aviso.
/// C-02: inicio con correo y recuperación de contraseña (sin revocaciones pendientes, ADR 0011).
/// C-03: perfil (repositorio, marca de perfil confirmado de P-2, procesador y descargas de fotos) y sus ViewModels.
/// C-05: tutela, reloj civil de la CDMX y los ViewModels de la fecha de nacimiento y la tutela.
@MainActor
final class ContenedorDeDependencias {
    /// C-02 · Tope del arranque (R-2): sin red, cerrar la recuperación abandonada no bloquea más de 10 s.
    static let topeDelArranque: Duration = .seconds(10)

    private let repositorioDeReglas: RepositorioDeReglas = RepositorioDeReglasPorDefecto()
    private let repositorioDeSesion: RepositorioDeSesion
    private let repositorioDeRegistro: RepositorioDeRegistro
    private let repositorioDeConsentimiento: RepositorioDeConsentimiento
    private let repositorioDeRecuperacion: RepositorioDeRecuperacion
    private let obtenedorDeGoogle: ObtenedorDeCredencial
    // C-03
    private let repositorioDePerfil: RepositorioDePerfil
    private let lectorDeFotoDePerfil: LectorDeFotoDePerfil
    private let marcaDePerfil: MarcaDePerfilConfirmado
    private let procesadorDeFoto: ProcesadorDeFoto = ProcesadorDeFotoImageIO()
    private let descargadorDeFoto: DescargadorDeFotoDePrecarga
    // C-05
    private let repositorioDeTutela: RepositorioDeTutela
    private let reloj: RelojCivil
    let accesoViewModel: AccesoViewModel
    let avisoViewModel: AvisoDePrivacidadViewModel
    /// C-01 · P-5: `nil` mientras no exista la URL pública del aviso (el enlace se muestra deshabilitado).
    let urlDelAviso: URL?

    /// Las llaves llegan de Secrets.xcconfig → Info.plist. Si faltan, la app arranca igual y Acceso muestra
    /// «Configuración de Supabase incompleta» al intentar entrar (ADR 0006).
    /// C-02 · R-15: `repositorioDeRegistro` y `repositorioDeRecuperacion` solo se pasan en las pruebas de RugbyAppTests
    /// (canjes que fallan sin red real); la app usa los de Supabase.
    init(info: [String: Any] = Bundle.main.infoDictionary ?? [:], bundleID: String = Bundle.main.bundleIdentifier ?? "mx.rugbyapp",
         repositorioDeRegistro: RepositorioDeRegistro? = nil, repositorioDeRecuperacion: RepositorioDeRecuperacion? = nil) {
        func valor(_ clave: String) -> String {
            ((info[clave] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let esquemaDeGoogle = ((info["CFBundleURLTypes"] as? [[String: Any]]) ?? [])
            .flatMap { ($0["CFBundleURLSchemes"] as? [String]) ?? [] }
            .first { $0.hasPrefix("com.googleusercontent.apps.") } ?? ""

        // C-01 · Un solo cliente de Supabase (Auth + PostgREST) para toda la app (ADR 0006): sesión, registro y
        // consentimiento comparten la sesión y el code_verifier de PKCE en el mismo Keychain.
        let cliente = ClienteSupabase(
            configuracion: ConfiguracionDeSupabase(url: valor("SupabaseURL"), anonKey: valor("SupabaseAnonKey")),
            almacen: AlmacenDeSesionKeychain(servicio: "\(bundleID).sesion")
        )
        // H-1: el decorador borra también el estado que GoogleSignIn deja en el Keychain.
        var repositorioDeSesion: RepositorioDeSesion = RepositorioDeSesionSinRastroDeGoogle(RepositorioDeSesionSupabase(cliente: cliente))
        var repositorioDeRegistro: RepositorioDeRegistro = repositorioDeRegistro ?? RepositorioDeRegistroSupabase(cliente: cliente)
        var repositorioDeConsentimiento: RepositorioDeConsentimiento = RepositorioDeConsentimientoSupabase(cliente: cliente)
        // C-03 · Perfil (ADR 0012) y la marca de P-2 (solo el id del usuario, en UserDefaults).
        let perfil = RepositorioDePerfilSupabase(cliente: cliente)
        var repositorioDePerfil: RepositorioDePerfil = perfil
        var lectorDeFotoDePerfil: LectorDeFotoDePerfil = perfil
        var marcaDePerfil: MarcaDePerfilConfirmado = AlmacenDeMarcaDePerfil()
        var descargadorDeFoto: DescargadorDeFotoDePrecarga = DescargadorDeFotoDeGoogle()
        // C-05 · Tutela (ADR 0015) y el «hoy» de la CDMX (P-6).
        var repositorioDeTutela: RepositorioDeTutela = RepositorioDeTutelaSupabase(cliente: cliente)
        var reloj: RelojCivil = RelojCivilDelSistema()
        #if DEBUG
        // C-03 · CP-177 (UI): las pruebas de UI arrancan la app con un escenario de fakes, sin red real. Solo en Debug.
        if let escenario = EscenarioDePruebaDePerfil(entorno: ProcessInfo.processInfo.environment) {
            repositorioDeSesion = escenario.sesion
            repositorioDeRegistro = escenario.registro // R-31 · CP-177f: el enlace del correo, sin red real
            repositorioDeConsentimiento = escenario.consentimiento
            repositorioDePerfil = escenario.perfil
            lectorDeFotoDePerfil = escenario.perfil
            marcaDePerfil = escenario.marca
            descargadorDeFoto = escenario.descargador
            repositorioDeTutela = escenario.tutela
            reloj = escenario.reloj
        }
        #endif
        self.repositorioDeSesion = repositorioDeSesion
        self.repositorioDeRegistro = repositorioDeRegistro
        self.repositorioDeConsentimiento = repositorioDeConsentimiento
        self.repositorioDePerfil = repositorioDePerfil
        self.lectorDeFotoDePerfil = lectorDeFotoDePerfil
        self.marcaDePerfil = marcaDePerfil
        self.descargadorDeFoto = descargadorDeFoto
        self.repositorioDeTutela = repositorioDeTutela
        self.reloj = reloj
        self.repositorioDeRecuperacion = repositorioDeRecuperacion ?? RepositorioDeRecuperacionSupabase(cliente: cliente)
        obtenedorDeGoogle = ObtenedorDeCredencialGoogle(
            clientID: valor("GIDClientID"),
            serverClientID: valor("GIDServerClientID"),
            esquemaDeURL: esquemaDeGoogle
        )
        urlDelAviso = URL(string: valor("AvisoDePrivacidadURL")).flatMap { $0.scheme == "https" ? $0 : nil }
        // C-03 · P-2: cerrar sesión borra la marca de perfil confirmado (CP-177e).
        let cerrarSesion = CerrarSesionUseCase(repositorio: repositorioDeSesion, marca: marcaDePerfil)
        accesoViewModel = AccesoViewModel(
            iniciarSesion: Self.iniciarSesion(obtenedorDeGoogle, repositorioDeSesion),
            obtenerSesionActual: ObtenerSesionActualUseCase(repositorio: repositorioDeSesion),
            cerrarSesion: cerrarSesion
        )
        avisoViewModel = AvisoDePrivacidadViewModel(
            aceptar: AceptarAvisoDePrivacidadUseCase(repositorio: repositorioDeConsentimiento),
            rechazar: RechazarAvisoDePrivacidadUseCase(repositorio: repositorioDeConsentimiento, cerrarSesion: cerrarSesion),
            consultar: ConsultarAvisoAceptadoUseCase(repositorio: repositorioDeConsentimiento),
            obtenerSesionActual: ObtenerSesionActualUseCase(repositorio: repositorioDeSesion)
        )
    }

    private static func iniciarSesion(
        _ obtenedor: ObtenedorDeCredencial,
        _ repositorio: RepositorioDeSesion
    ) -> IniciarSesionUseCase {
        IniciarSesionUseCase(
            generadorDeNonce: GeneradorDeNonceSeguro(),
            hashDeNonce: HashDeNonceSHA256(),
            obtenedor: obtenedor,
            repositorio: repositorio
        )
    }

    private var obtenerModalidades: ObtenerModalidadesUseCase {
        ObtenerModalidadesUseCase(repositorio: repositorioDeReglas)
    }

    func inicioViewModel() -> InicioViewModel {
        InicioViewModel(obtenerModalidades: obtenerModalidades)
    }

    var obtenerSesionActual: ObtenerSesionActualUseCase {
        ObtenerSesionActualUseCase(repositorio: repositorioDeSesion)
    }

    /// C-01 · H-6: al arrancar no se pide el aviso si llegó un enlace del correo (lo consulta el flujo del enlace).
    var hayQuePedirElAvisoAlArrancar: HayQuePedirElAvisoAlArrancarUseCase {
        HayQuePedirElAvisoAlArrancarUseCase(
            obtenerSesionActual: obtenerSesionActual,
            consultar: ConsultarAvisoAceptadoUseCase(repositorio: repositorioDeConsentimiento)
        )
    }

    // MARK: - C-02 · Recuperación

    private var cerrarSesion: CerrarSesionUseCase {
        CerrarSesionUseCase(repositorio: repositorioDeSesion, marca: marcaDePerfil)
    }

    var cerrarRecuperacionAbandonada: CerrarRecuperacionAbandonadaUseCase {
        CerrarRecuperacionAbandonadaUseCase(repositorio: repositorioDeRecuperacion, cerrarSesion: cerrarSesion)
    }

    // MARK: - ViewModels nuevos cada vez (lo escrito vive solo en memoria y se olvida al cerrar sesión)

    /// C-01 · Uno nuevo cada vez que se empieza un registro: lo marcado vive solo en memoria (AT-17) y se olvida al
    /// rechazar el aviso.
    func registroViewModel() -> RegistroViewModel {
        RegistroViewModel(
            registrar: RegistrarUsuarioUseCase(validador: ValidadorDeRegistro(), repositorio: repositorioDeRegistro),
            reenviar: ReenviarVerificacionUseCase(repositorio: repositorioDeRegistro),
            confirmarCorreo: ConfirmarCorreoUseCase(repositorio: repositorioDeRegistro),
            aceptarAviso: AceptarAvisoDePrivacidadUseCase(repositorio: repositorioDeConsentimiento),
            iniciarSesion: Self.iniciarSesion(obtenedorDeGoogle, repositorioDeSesion)
        )
    }

    func iniciarSesionViewModel() -> IniciarSesionViewModel {
        IniciarSesionViewModel(
            iniciarConCorreo: IniciarSesionConCorreoUseCase(repositorio: repositorioDeSesion),
            iniciarConGoogle: Self.iniciarSesion(obtenedorDeGoogle, repositorioDeSesion),
            reenviar: ReenviarVerificacionUseCase(repositorio: repositorioDeRegistro)
        )
    }

    func recuperarContrasenaViewModel(correo: String) -> RecuperarContrasenaViewModel {
        RecuperarContrasenaViewModel(pedir: PedirRecuperacionDeContrasenaUseCase(repositorio: repositorioDeRecuperacion), correo: correo)
    }

    func nuevaContrasenaViewModel() -> NuevaContrasenaViewModel {
        NuevaContrasenaViewModel(
            confirmar: ConfirmarRecuperacionDeContrasenaUseCase(repositorio: repositorioDeRecuperacion),
            restablecer: RestablecerContrasenaUseCase(repositorio: repositorioDeRecuperacion),
            abandonar: cerrarRecuperacionAbandonada
        )
    }

    func enlaceInvalidoViewModel(tipo: TipoDeEnlace, correoConocido: String?) -> EnlaceInvalidoViewModel {
        EnlaceInvalidoViewModel(tipo: tipo, correoConocido: correoConocido, reenviar: ReenviarVerificacionUseCase(repositorio: repositorioDeRegistro))
    }

    // MARK: - C-03 · Perfil

    /// Candado de CA-7 (P-2).
    var hayQueCrearElPerfil: HayQueCrearElPerfilUseCase {
        HayQueCrearElPerfilUseCase(repositorio: repositorioDePerfil, marca: marcaDePerfil)
    }

    func tiposDePerfilViewModel(precarga: DatosDePerfilPrecargados) -> TiposDePerfilViewModel {
        TiposDePerfilViewModel(tipos: precarga.tipos)
    }

    /// Uno nuevo por cada vez que se pide el perfil: lo llenado vive solo en memoria (§3.6).
    func crearPerfilViewModel(precarga: DatosDePerfilPrecargados) -> CrearPerfilViewModel {
        CrearPerfilViewModel(
            crear: CrearPerfilUseCase(validador: ValidadorDePerfil(), procesador: procesadorDeFoto,
                                      repositorio: repositorioDePerfil, marca: marcaDePerfil, reloj: reloj),
            descargarPrecarga: DescargarFotoDePrecargaUseCase(descargador: descargadorDeFoto),
            precarga: precarga,
            reloj: reloj
        )
    }

    func miPerfilViewModel(perfil: Perfil) -> MiPerfilViewModel {
        MiPerfilViewModel(perfil: perfil, leerFoto: LeerFotoDePerfilUseCase(lector: lectorDeFotoDePerfil), reloj: reloj,
                          obtenerEstadoDelMenor: obtenerEstadoDelMenor)
    }

    // MARK: - C-05 · Fecha de nacimiento y tutela

    /// Gate de D-1, después del de perfil.
    var hayQuePedirLaFechaDeNacimiento: HayQuePedirLaFechaDeNacimientoUseCase {
        HayQuePedirLaFechaDeNacimientoUseCase(repositorio: repositorioDePerfil, marca: marcaDePerfil)
    }

    var obtenerPerfilPropio: ObtenerPerfilPropioUseCase {
        ObtenerPerfilPropioUseCase(repositorio: repositorioDePerfil)
    }

    private var obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase {
        ObtenerEstadoDelMenorUseCase(perfil: repositorioDePerfil, tutela: repositorioDeTutela, reloj: reloj)
    }

    func fechaDeNacimientoViewModel() -> FechaDeNacimientoViewModel {
        FechaDeNacimientoViewModel(registrar: RegistrarFechaDeNacimientoUseCase(
            validador: ValidadorDeFechaDeNacimiento(), repositorio: repositorioDePerfil, reloj: reloj), reloj: reloj)
    }

    func misVinculosViewModel(esAdulto: Bool) -> MisVinculosViewModel {
        MisVinculosViewModel(obtener: ObtenerMisVinculosUseCase(repositorio: repositorioDeTutela),
                             obtenerEstadoDelMenor: obtenerEstadoDelMenor, esAdulto: esAdulto)
    }

    func codigoDeVinculoViewModel(esAdulto: Bool) -> CodigoDeVinculoViewModel {
        CodigoDeVinculoViewModel(generar: GenerarCodigoDeVinculoUseCase(repositorio: repositorioDeTutela), esAdulto: esAdulto)
    }

    func vincularViewModel() -> VincularViewModel {
        VincularViewModel(vincular: VincularTutorUseCase(repositorio: repositorioDeTutela))
    }

    func autorizarMenorViewModel(menor: Vinculo) -> AutorizarMenorViewModel {
        AutorizarMenorViewModel(menor: menor, autorizar: AutorizarMenorUseCase(repositorio: repositorioDeTutela))
    }

    func perfilDelMenorViewModel(menor: Vinculo) -> PerfilDelMenorViewModel {
        PerfilDelMenorViewModel(
            menor: menor,
            aprobarFoto: AprobarFotoDelMenorUseCase(repositorio: repositorioDeTutela),
            leerFoto: LeerFotoDelMenorUseCase(repositorio: repositorioDeTutela,
                                              leerFoto: LeerFotoDePerfilUseCase(lector: lectorDeFotoDePerfil)),
            corregirFecha: CorregirFechaDelMenorUseCase(validador: ValidadorDeFechaDeNacimiento(), repositorio: repositorioDeTutela,
                                                        reloj: reloj),
            reloj: reloj
        )
    }

    func precargarPerfil(_ sesion: Sesion?) -> DatosDePerfilPrecargados {
        PrecargarPerfilUseCase().ejecutar(sesion: sesion ?? Sesion(usuarioId: "", correo: nil))
    }
}
