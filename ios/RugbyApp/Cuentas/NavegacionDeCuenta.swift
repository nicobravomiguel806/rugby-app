import CryptoKit
import Foundation
import Observation
import os
import Domain
import Presentation

/// C-01 · Navegación de la cuenta (§3.6 del contrato). Vive en App porque solo decide qué pantalla sigue; las reglas
/// están en los casos de uso. Espejo en Android: la navegación de MainActivity.
/// C-02 · Iniciar sesión, Recuperar contraseña, Nueva contraseña, Enlace inválido y el arranque serializado.
/// C-03 · El perfil (§3.8): ¿Cómo participas?, Crea tu perfil, Mi perfil y «Necesitas conexión» (P-2), con el candado de
/// CA-7 después de aceptar el aviso, al arrancar y después de iniciar sesión. «Próximamente» ya no existe.
/// C-05 · Gate «Tu fecha de nacimiento» después del de perfil (D-1) y las pantallas de la tutela (§3.8).
enum PasoDeCuenta: Hashable {
    case registro, verifica, aviso, activada
    case iniciarSesion, recuperar, nuevaContrasena, enlaceInvalido
    case tiposDePerfil, datosDePerfil, miPerfil, perfilSinConexion
    case fechaDeNacimiento, misVinculos, codigoDeVinculo, vincular, autorizarMenor, perfilDelMenor
}

@MainActor
@Observable
final class NavegacionDeCuenta {
    var mostrarCuenta = false
    var ruta: [PasoDeCuenta] = []
    /// Sin sesión la hoja abre en Bienvenida; con sesión, en Acceso («Cuenta», SP-04 / P-8).
    private(set) var empiezaEnAcceso = false
    private(set) var registro: RegistroViewModel
    private(set) var iniciarSesion: IniciarSesionViewModel
    private(set) var recuperar: RecuperarContrasenaViewModel
    private(set) var nuevaContrasena: NuevaContrasenaViewModel
    private(set) var enlaceInvalido: EnlaceInvalidoViewModel
    private(set) var sesionActivada: Sesion?
    /// C-03 · Los pasos del perfil. Viven mientras se crea: «Atrás» desde los datos vuelve a los tipos sin perder nada.
    private(set) var tiposDePerfil: TiposDePerfilViewModel?
    private(set) var crearPerfil: CrearPerfilViewModel?
    private(set) var miPerfil: MiPerfilViewModel?
    /// C-05 · Gate de la fecha y la tutela. Viven mientras la hoja está abierta (nada se guarda en el dispositivo).
    private(set) var fechaDeNacimiento: FechaDeNacimientoViewModel?
    private(set) var misVinculos: MisVinculosViewModel?
    private(set) var codigoDeVinculo: CodigoDeVinculoViewModel?
    private(set) var vincular: VincularViewModel?
    private(set) var autorizarMenor: AutorizarMenorViewModel?
    private(set) var perfilDelMenor: PerfilDelMenorViewModel?
    /// R-2 · Con sesión, perfil y fecha, la hoja «Cuenta» ofrece «Mi perfil» (y desde ahí Mis vínculos). Solo en memoria.
    private(set) var perfilDeLaCuenta: Perfil?
    /// H-6 · Si en esta ejecución ya llegó un enlace del correo (solo en memoria).
    private(set) var llegoUnEnlace = false
    /// C-02 · Ronda 2+3: cuántos canjes de enlaces del correo se iniciaron en esta ejecución (uno por enlace).
    private(set) var canjesIniciados = 0
    /// SHA-256 de los enlaces del correo recibidos en esta ejecución (solo en memoria; R-19: nunca la URL con el `code`).
    /// R-15 (regla del PO): un enlace de verificación repetido se ignora si su canje está en curso, terminó en éxito o en
    /// `enlaceInvalido`; si terminó en un error pasajero, se quita y volver a tocarlo lo reintenta.
    /// R-21 (PO, opción B): un enlace de recuperación repetido se ignora siempre.
    private var enlacesRecibidos: Set<SHA256.Digest> = []

    private let contenedor: ContenedorDeDependencias
    /// C-02 · §3.6: la recuperación abandonada se cierra antes de cualquier otra acción (hasta 10 s, R-2).
    private var preparacion: Task<Void, Never>?

    init(contenedor: ContenedorDeDependencias) {
        self.contenedor = contenedor
        self.registro = contenedor.registroViewModel()
        self.iniciarSesion = contenedor.iniciarSesionViewModel()
        self.recuperar = contenedor.recuperarContrasenaViewModel(correo: "")
        self.nuevaContrasena = contenedor.nuevaContrasenaViewModel()
        self.enlaceInvalido = contenedor.enlaceInvalidoViewModel(tipo: .verificacion, correoConocido: nil)
    }

    var aviso: AvisoDePrivacidadViewModel { contenedor.avisoViewModel }
    var acceso: AccesoViewModel { contenedor.accesoViewModel }
    var urlDelAviso: URL? { contenedor.urlDelAviso }
    /// Sin gesto para descartar la hoja: en el aviso (CA-9), en Nueva contraseña (salir = «Cancelar», P-7) y en los pasos
    /// del perfil (C-03, CA-7: sin perfil no se entra; la única salida es «Cerrar sesión»).
    var sinGestoParaCerrar: Bool {
        guard let ultimo = ruta.last else { return false }
        return [.aviso, .nuevaContrasena, .tiposDePerfil, .datosDePerfil, .miPerfil, .perfilSinConexion, .fechaDeNacimiento]
            .contains(ultimo)
    }

    /// C-02 · Lo primero del arranque, una sola vez. Los enlaces que lleguen esperan a que termine (§3.6).
    private func prepararArranque() async {
        if preparacion == nil {
            let contenedor = contenedor
            preparacion = Task {
                await Self.prepararConTope(ContenedorDeDependencias.topeDelArranque,
                                           cerrarAbandonada: contenedor.cerrarRecuperacionAbandonada)
            }
        }
        await preparacion?.value
    }

    /// Recuperación abandonada, antes de cualquier otra acción y con tope (R-2): cerrar la sesión intenta revocarla en el
    /// servidor y, sin red, no puede alargar el arranque (ADR 0011).
    static func prepararConTope(_ tope: Duration, cerrarAbandonada: CerrarRecuperacionAbandonadaUseCase) async {
        await conTope(tope) {
            try? await cerrarAbandonada.ejecutar()
        }
    }

    /// Corre `trabajo` hasta `tope`; si se pasa, sigue sin esperarlo (P-4: sin red la app no se bloquea).
    private static func conTope(_ tope: Duration, _ trabajo: @escaping @Sendable () async -> Void) async {
        await withTaskGroup(of: Void.self) { grupo in
            grupo.addTask { await trabajo() }
            grupo.addTask { try? await Task.sleep(for: tope) }
            await grupo.next()
            grupo.cancelAll()
        }
    }

    /// App cerrada sin decidir o cuenta de SP-04 sin aviso: se vuelve a pedir. Sin red no se bloquea (§3.6, CP-164d).
    /// H-6: si llega un enlace del correo antes o durante la consulta, no se pide aquí; lo consulta el flujo del
    /// enlace después de registrar lo marcado en el formulario (CP-164e).
    func alArrancar() async {
        await prepararArranque()
        let pedir = await contenedor.hayQuePedirElAvisoAlArrancar.ejecutar(llegoUnEnlace: { [weak self] in
            await self?.llegoUnEnlace ?? true
        })
        guard !llegoUnEnlace else { return }
        if pedir {
            mostrarAviso()
        } else {
            await comprobarPerfil() // C-03 · CA-7: con sesión y aviso, sin perfil no se entra (§3.8)
        }
    }

    /// H-6 · Se llama en cuanto llega el enlace, antes de procesarlo, para que el arranque no pida el aviso.
    func anotarEnlace() {
        llegoUnEnlace = true
    }

    func abrirCuenta() async {
        empiezaEnAcceso = await contenedor.obtenerSesionActual.ejecutar() != nil
        perfilDeLaCuenta = nil
        ruta = []
        mostrarCuenta = true
        // R-2: sin red o sin fecha no se ofrece «Mi perfil» (los gates de CA-7 y D-1 siguen igual).
        guard empiezaEnAcceso, let perfil = try? await contenedor.obtenerPerfilPropio.ejecutar(),
              perfil.fechaDeNacimiento != nil else { return }
        perfilDeLaCuenta = perfil
    }

    /// R-2 · «Mi perfil» en la hoja «Cuenta».
    func abrirMiPerfilDesdeCuenta() {
        guard let perfil = perfilDeLaCuenta else { return }
        miPerfil = contenedor.miPerfilViewModel(perfil: perfil)
        ruta.append(.miPerfil)
    }

    // MARK: - Bienvenida e Iniciar sesión

    func irAIniciarSesion() {
        iniciarSesion = contenedor.iniciarSesionViewModel()
        ruta.append(.iniciarSesion)
    }

    func irARecuperar(correo: String) {
        recuperar = contenedor.recuperarContrasenaViewModel(correo: correo)
        ruta.append(.recuperar)
    }

    func cambioEnInicioDeSesion(_ estado: EstadoDeInicioDeSesion) {
        if case let .conSesion(sesion) = estado {
            Task { await trasIniciarSesion(sesion, cerrarHoja: true) }
        }
    }

    func cambioEnRegistro(_ estado: EstadoDeRegistro) {
        switch estado {
        case .enlaceEnviado:
            if ruta.last != .verifica { ruta.append(.verifica) }
        case let .sesionIniciada(sesion):
            Task { await trasIniciarSesion(sesion, desdeRegistro: true) }
        case .error(.enlaceInvalido) where ruta.last == .verifica:
            // C-02 · CA-8: pantalla Enlace inválido. Si la app se abrió desde el enlace no conoce el correo y lo pide.
            // R-6: solo desde Verifica tu correo (donde se canjea), así llegar dos veces no la repite.
            let correo = registro.correo.trimmingCharacters(in: .whitespacesAndNewlines)
            enlaceInvalido = contenedor.enlaceInvalidoViewModel(tipo: .verificacion, correoConocido: correo.isEmpty ? nil : correo)
            ruta = [.enlaceInvalido]
        default:
            break
        }
    }

    func cambioEnAcceso(_ estado: EstadoDeAcceso) {
        switch estado {
        case let .conSesion(sesion):
            Task { await trasIniciarSesion(sesion) }
        case .sinSesion where empiezaEnAcceso:
            // C-02 · CA-3: tras cerrar sesión vuelve a Bienvenida y se olvida lo escrito en memoria.
            reiniciarCuenta()
        default:
            break
        }
    }

    func cambioEnAviso(_ estado: EstadoDelAviso) async {
        switch estado {
        case .aceptado:
            // C-03 · CA-7: el perfil se crea justo después de aceptar el aviso (§3.8). Si ya existe, a Inicio.
            if await comprobarPerfil() == .listo { cerrarHoja() }
        case .rechazado:
            // CA-9: sesión cerrada y nada guardado. Se olvida también lo marcado en memoria y se vuelve a Bienvenida.
            reiniciarCuenta()
            await acceso.cargar()
        default:
            break
        }
    }

    // MARK: - Enlaces del correo (ADR 0008)

    /// C-02 · Ronda 2+3: punto de entrada único de los enlaces del correo, llegue por `onOpenURL` o por las opciones de
    /// conexión de la escena (arranque en frío). Devuelve la tarea del canje, o `nil` si la URL no es del correo.
    @discardableResult
    func recibirURL(_ url: URL, camino: CaminoDelEnlace) -> Task<Void, Never>? {
        let clase = ClaseDeEnlace(url)
        RegistroDeEnlaces.logger.notice("llega por \(camino.rawValue, privacy: .public): enlace=\(clase.rawValue, privacy: .public) error=\(ClaseDeEnlace.traeError(url), privacy: .public)")
        switch clase {
        case .verificacion:
            anotarEnlace() // H-6: antes de la tarea, para que alArrancar no pida el aviso
            return Task { await recibirEnlace(url.absoluteString) }
        case .recuperacion:
            anotarEnlace()
            return Task { await recibirEnlaceDeRecuperacion(url.absoluteString) }
        case .otro:
            return nil
        }
    }

    /// `rugbyapp://auth-callback?code=…`.
    func recibirEnlace(_ enlace: String) async {
        anotarEnlace()
        guard esNuevo(enlace, clase: .verificacion) else { return }
        await prepararArranque()
        empiezaEnAcceso = false
        mostrarCuenta = true
        if ruta.last != .verifica { ruta = [.registro, .verifica] }
        canjesIniciados += 1
        let registro = registro
        await registro.confirmarEnlace(enlace)
        if case let .error(error) = registro.estado, [.sinConexion, .demasiadosIntentos, .desconocido].contains(error) {
            olvidar(enlace)
        }
        irAEnlaceInvalidoSiElCanjeFallo()
    }

    /// C-02 · `rugbyapp://recuperar-contrasena?code=…`. Espera al arranque: si no, la recuperación abandonada de antes
    /// podría cerrar la sesión recién canjeada.
    func recibirEnlaceDeRecuperacion(_ enlace: String) async {
        anotarEnlace()
        guard esNuevo(enlace, clase: .recuperacion) else { return }
        await prepararArranque()
        empiezaEnAcceso = false
        mostrarCuenta = true
        nuevaContrasena = contenedor.nuevaContrasenaViewModel()
        ruta = [.nuevaContrasena]
        canjesIniciados += 1
        let nuevaContrasena = nuevaContrasena
        // R-21 (PO, opción B): el hash de recuperación nunca se quita; tras `canjeFallido` reintenta solo «Reintentar» (R-3).
        await nuevaContrasena.confirmarEnlace(enlace)
        irAEnlaceInvalidoSiElCanjeFallo()
    }

    /// C-02 · R-6 (CA-8): Enlace inválido se deriva del estado actual de los ViewModel que guarda esta navegación, no de
    /// un cambio observado por la vista. En frío el canje falla antes de que la hoja se presente y su `.onChange` no se
    /// entera. Se llama al terminar el canje y al aparecer la hoja; si ya se navegó, no hace nada.
    func irAEnlaceInvalidoSiElCanjeFallo() {
        if registro.estado == .error(.enlaceInvalido) { cambioEnRegistro(registro.estado) }
        if nuevaContrasena.estado == .enlaceInvalido { cambioEnNuevaContrasena(nuevaContrasena.estado) }
    }

    func cambioEnNuevaContrasena(_ estado: EstadoDeNuevaContrasena) {
        switch estado {
        case .enlaceInvalido where ruta.last == .nuevaContrasena: // R-6: solo desde Nueva contraseña, una vez
            enlaceInvalido = contenedor.enlaceInvalidoViewModel(tipo: .recuperacion, correoConocido: nil)
            ruta = [.enlaceInvalido]
        case let .guardada(sesion):
            Task { await trasIniciarSesion(sesion, cerrarHoja: true) }
        case .abandonada:
            // P-7: se cierra la sesión de recuperación y vuelve a Iniciar sesión.
            iniciarSesion = contenedor.iniciarSesionViewModel()
            ruta = [.iniciarSesion]
        default:
            break
        }
    }

    func cambioEnEnlaceInvalido(irARecuperar: Bool) {
        guard irARecuperar else { return }
        enlaceInvalido.yaSeFueARecuperar()
        self.irARecuperar(correo: "")
    }

    // MARK: - Apoyo

    /// C-02 · Ronda 2+3: el canje de un enlace ocurre una sola vez. Se comprueba antes de cualquier `await`, así que dos
    /// entregas seguidas de la misma URL no pueden pasar las dos.
    private func esNuevo(_ enlace: String, clase: ClaseDeEnlace) -> Bool {
        let nuevo = enlacesRecibidos.insert(SHA256.hash(data: Data(enlace.utf8))).inserted
        let url = URL(string: enlace)
        RegistroDeEnlaces.logger.notice("canje: enlace=\(clase.rawValue, privacy: .public) error=\(url.map(ClaseDeEnlace.traeError) ?? false, privacy: .public) canje=\(nuevo ? "nuevo" : "repetido", privacy: .public)")
        return nuevo
    }

    /// R-15: el canje de verificación terminó en un error pasajero; el mismo enlace se podrá canjear otra vez.
    private func olvidar(_ enlace: String) {
        enlacesRecibidos.remove(SHA256.hash(data: Data(enlace.utf8)))
    }

    /// `desdeRegistro`: muestra Cuenta activada. `cerrarHoja` (C-02, Iniciar sesión y Nueva contraseña): se cierra la
    /// hoja y queda el Inicio provisional (§3.6; la barra de pestañas llega en C-08). Acceso no cierra la hoja.
    private func trasIniciarSesion(_ sesion: Sesion, desdeRegistro: Bool = false, cerrarHoja: Bool = false) async {
        if await aviso.hayQuePedirlo(siFalla: true) {
            mostrarAviso()
        } else if desdeRegistro {
            sesionActivada = sesion
            ruta = [.activada]
        } else if await comprobarPerfil(sesion) == .listo, cerrarHoja {
            // C-03 · CA-7: la misma consulta del perfil después de iniciar sesión (§3.8).
            self.cerrarHoja()
        }
    }

    // MARK: - C-03 · Perfil (§3.8)

    /// Candado de CA-7 (P-2). Sin sesión no hace nada (`nil`). Sin perfil abre «¿Cómo participas?»; sin red y sin la
    /// marca, «Necesitas conexión». Con `.listo` no navega: decide quien llama.
    @discardableResult
    func comprobarPerfil(_ conocida: Sesion? = nil) async -> EstadoDelPerfil? {
        let sesion: Sesion?
        if let conocida { sesion = conocida } else { sesion = await contenedor.obtenerSesionActual.ejecutar() }
        guard let sesion else { return nil }
        let estado = await contenedor.hayQueCrearElPerfil.ejecutar(usuarioId: sesion.usuarioId)
        switch estado {
        case .listo:
            // C-05 · D-1: después del gate de perfil, el de la fecha de nacimiento (§3.8).
            switch await contenedor.hayQuePedirLaFechaDeNacimiento.ejecutar(usuarioId: sesion.usuarioId) {
            case .lista:
                break
            case .hayQuePedirla:
                fechaDeNacimiento = contenedor.fechaDeNacimientoViewModel()
                ruta = [.fechaDeNacimiento]
                mostrarCuenta = true
                return .hayQueCrearlo
            case .sinConexion:
                ruta = [.perfilSinConexion]
                mostrarCuenta = true
                return .sinConexion
            }
        case .hayQueCrearlo:
            let precarga = contenedor.precargarPerfil(sesion)
            tiposDePerfil = contenedor.tiposDePerfilViewModel(precarga: precarga)
            crearPerfil = contenedor.crearPerfilViewModel(precarga: precarga)
            ruta = [.tiposDePerfil]
            mostrarCuenta = true
        case .sinConexion:
            ruta = [.perfilSinConexion]
            mostrarCuenta = true
        }
        return estado
    }

    /// R-31 · Cada vez que la cuenta vuelve a Inicio (se cierra la hoja: Cuenta activada, Verifica tu correo, Enlace
    /// inválido o cualquier otra), con sesión se pasa otra vez por el candado de CA-7. Sin sesión no hace nada; sin red y
    /// sin la marca, «Necesitas conexión». Espejo de `alVolverAInicio` en Android (al volver a la ruta de Inicio).
    /// R-37 · El mismo orden que `alArrancar`: primero el aviso (sin red no se bloquea, §3.6), luego el perfil.
    func alVolverAInicio() async {
        if await aviso.hayQuePedirlo(siFalla: false) {
            mostrarAviso()
        } else {
            await comprobarPerfil()
        }
    }

    /// «Crear mi perfil» en Cuenta activada (C-01) sigue el mismo camino que después del aviso.
    func crearMiPerfil() async {
        if await comprobarPerfil() == .listo { cerrarHoja() }
    }

    /// «Continuar» en «¿Cómo participas?»: los tipos pasan al formulario, que conserva lo ya llenado.
    func continuarConLosDatos() {
        guard let tipos = tiposDePerfil?.tipos else { return }
        crearPerfil?.tipos = tipos
        if ruta.last != .datosDePerfil { ruta.append(.datosDePerfil) }
    }

    /// Creado o ya existente (CA-9): «Mi perfil». C-05 · Si el que ya existía no tiene fecha, primero el gate (D-1).
    func cambioEnCrearPerfil(_ estado: EstadoDeCrearPerfil?) {
        guard case let .guardado(perfil) = estado, ruta.last == .datosDePerfil else { return }
        if perfil.fechaDeNacimiento == nil {
            fechaDeNacimiento = contenedor.fechaDeNacimientoViewModel()
            ruta = [.fechaDeNacimiento]
            return
        }
        miPerfil = contenedor.miPerfilViewModel(perfil: perfil)
        ruta = [.miPerfil]
    }

    // MARK: - C-05 · Fecha de nacimiento y tutela (§3.8)

    /// Fecha guardada (o ya la tenía otro dispositivo): se vuelve a leer el perfil y se muestra «Mi perfil», donde está
    /// la fila para vincularse.
    func cambioEnFechaDeNacimiento(_ estado: EstadoDeFechaDeNacimiento?) async {
        guard estado == .guardada, ruta.last == .fechaDeNacimiento else { return }
        guard let perfil = try? await contenedor.obtenerPerfilPropio.ejecutar(), perfil.fechaDeNacimiento != nil else {
            await reintentarPerfil()
            return
        }
        miPerfil = contenedor.miPerfilViewModel(perfil: perfil)
        ruta = [.miPerfil]
    }

    func abrirMisVinculos() {
        guard let esAdulto = miPerfil?.esAdulto else { return }
        misVinculos = contenedor.misVinculosViewModel(esAdulto: esAdulto)
        ruta.append(.misVinculos)
    }

    func abrirCodigoDeVinculo() {
        codigoDeVinculo = contenedor.codigoDeVinculoViewModel(esAdulto: misVinculos?.esAdulto ?? true)
        ruta.append(.codigoDeVinculo)
    }

    func abrirVincular() {
        vincular = contenedor.vincularViewModel()
        ruta.append(.vincular)
    }

    /// Después de vincular: el tutor va a autorizar al menor; el menor vuelve a «Mis vínculos» actualizado.
    func cambioEnVincular(_ estado: EstadoDeVincular?) async {
        guard case let .vinculado(resultado) = estado, ruta.last == .vincular else { return }
        ruta.removeLast()
        let vinculo = resultado.vinculo
        if vinculo.rol == .soyTutor {
            abrir(vinculo)
        } else {
            await misVinculos?.cargar()
        }
    }

    /// Un menor de «Mis vínculos»: si falta la autorización, «Autoriza a <nombre>»; si no, su perfil.
    func abrir(_ vinculo: Vinculo) {
        guard vinculo.rol == .soyTutor, vinculo.estado != .terminado else { return }
        if vinculo.estado == .faltaAutorizacion {
            autorizarMenor = contenedor.autorizarMenorViewModel(menor: vinculo)
            ruta.append(.autorizarMenor)
        } else {
            perfilDelMenor = contenedor.perfilDelMenorViewModel(menor: vinculo)
            ruta.append(.perfilDelMenor)
        }
    }

    func cambioEnAutorizarMenor(_ estado: EstadoDeAutorizarMenor?) async {
        guard estado == .autorizado, ruta.last == .autorizarMenor, let menor = autorizarMenor?.menor else { return }
        ruta.removeLast()
        perfilDelMenor = contenedor.perfilDelMenorViewModel(menor: Vinculo(
            otraPersonaId: menor.otraPersonaId, nombre: menor.nombre, apellidos: menor.apellidos, rol: menor.rol,
            estado: .autorizado, fechaDeNacimiento: menor.fechaDeNacimiento))
        ruta.append(.perfilDelMenor)
        await misVinculos?.cargar()
    }

    /// «Continuar» en Mi perfil → Inicio provisional.
    func terminarPerfil() {
        cerrarHoja()
    }

    /// «Reintentar» en «Necesitas conexión» (P-2): vuelve a preguntar al servidor.
    func reintentarPerfil() async {
        if await comprobarPerfil() == .listo { cerrarHoja() }
    }

    /// La única salida de los pasos del perfil (§3.8): cierra la sesión y vuelve a Bienvenida, sin nada en memoria.
    func cerrarSesionDesdeElPerfil() async {
        await acceso.cerrarSesion()
        reiniciarCuenta()
    }

    private func cerrarHoja() {
        mostrarCuenta = false
        ruta = []
        olvidarPerfil()
    }

    private func olvidarPerfil() {
        tiposDePerfil = nil
        crearPerfil = nil
        miPerfil = nil
        fechaDeNacimiento = nil
        misVinculos = nil
        codigoDeVinculo = nil
        vincular = nil
        autorizarMenor = nil
        perfilDelMenor = nil
    }

    /// Se crean de nuevo los VM de la cuenta: lo escrito o marcado en memoria se olvida (CA-3).
    private func reiniciarCuenta() {
        registro = contenedor.registroViewModel()
        iniciarSesion = contenedor.iniciarSesionViewModel()
        recuperar = contenedor.recuperarContrasenaViewModel(correo: "")
        nuevaContrasena = contenedor.nuevaContrasenaViewModel()
        aviso.reiniciar()
        olvidarPerfil()
        perfilDeLaCuenta = nil
        empiezaEnAcceso = false
        ruta = []
    }

    private func mostrarAviso() {
        aviso.reiniciar()
        ruta = [.aviso]
        mostrarCuenta = true
    }
}
