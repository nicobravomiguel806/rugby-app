package mx.rugbyapp.app.di

import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton
import mx.rugbyapp.app.BuildConfig
import mx.rugbyapp.app.cuentas.ObtenedorDeCredencialGoogle
import mx.rugbyapp.app.cuentas.PreparacionDelArranque
import mx.rugbyapp.domain.cuentas.AceptarAvisoDePrivacidadUseCase
import mx.rugbyapp.domain.cuentas.AprobarFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.AutorizarMenorUseCase
import mx.rugbyapp.domain.cuentas.CorregirFechaDelMenorUseCase
import mx.rugbyapp.domain.cuentas.GenerarCodigoDeVinculoUseCase
import mx.rugbyapp.domain.cuentas.HayQuePedirLaFechaDeNacimientoUseCase
import mx.rugbyapp.domain.cuentas.ObtenerEstadoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.ObtenerMisVinculosUseCase
import mx.rugbyapp.domain.cuentas.ObtenerPerfilPropioUseCase
import mx.rugbyapp.domain.cuentas.RegistrarFechaDeNacimientoUseCase
import mx.rugbyapp.domain.cuentas.RelojCivil
import mx.rugbyapp.domain.cuentas.RepositorioDeTutela
import mx.rugbyapp.domain.cuentas.ValidadorDeFechaDeNacimiento
import mx.rugbyapp.domain.cuentas.VincularTutorUseCase
import mx.rugbyapp.domain.cuentas.CerrarRecuperacionAbandonadaUseCase
import mx.rugbyapp.domain.cuentas.CerrarSesionUseCase
import mx.rugbyapp.domain.cuentas.ConfirmarCorreoUseCase
import mx.rugbyapp.domain.cuentas.ConfirmarRecuperacionDeContrasenaUseCase
import mx.rugbyapp.domain.cuentas.ConsultarAvisoAceptadoUseCase
import mx.rugbyapp.domain.cuentas.CrearPerfilUseCase
import mx.rugbyapp.domain.cuentas.DescargadorDeFotoDePrecarga
import mx.rugbyapp.domain.cuentas.DescargarFotoDePrecargaUseCase
import mx.rugbyapp.domain.cuentas.HayQueCrearElPerfilUseCase
import mx.rugbyapp.domain.cuentas.LectorDeFotoDePerfil
import mx.rugbyapp.domain.cuentas.LeerFotoDePerfilUseCase
import mx.rugbyapp.domain.cuentas.LeerFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.MarcaDePerfilConfirmado
import mx.rugbyapp.domain.cuentas.PrecargarPerfilUseCase
import mx.rugbyapp.domain.cuentas.ProcesadorDeFoto
import mx.rugbyapp.domain.cuentas.RepositorioDePerfil
import mx.rugbyapp.domain.cuentas.ValidadorDePerfil
import mx.rugbyapp.domain.cuentas.GeneradorDeNonce
import mx.rugbyapp.domain.cuentas.HashDeNonce
import mx.rugbyapp.domain.cuentas.HayQuePedirElAvisoAlArrancarUseCase
import mx.rugbyapp.domain.cuentas.IniciarSesionConCorreoUseCase
import mx.rugbyapp.domain.cuentas.IniciarSesionUseCase
import mx.rugbyapp.domain.cuentas.ObtenerSesionActualUseCase
import mx.rugbyapp.domain.cuentas.PedirRecuperacionDeContrasenaUseCase
import mx.rugbyapp.domain.cuentas.RechazarAvisoDePrivacidadUseCase
import mx.rugbyapp.domain.cuentas.ReenviarVerificacionUseCase
import mx.rugbyapp.domain.cuentas.RegistrarUsuarioUseCase
import mx.rugbyapp.domain.cuentas.RepositorioDeConsentimiento
import mx.rugbyapp.domain.cuentas.RepositorioDeRecuperacion
import mx.rugbyapp.domain.cuentas.RepositorioDeRegistro
import mx.rugbyapp.domain.cuentas.RepositorioDeSesion
import mx.rugbyapp.domain.cuentas.RestablecerContrasenaUseCase
import mx.rugbyapp.domain.cuentas.ValidadorDeRegistro
import mx.rugbyapp.domain.rules.ObtenerModalidadesUseCase
import mx.rugbyapp.domain.rules.RepositorioDeReglas

/** Construye los casos de uso de Domain, que no llevan anotaciones de DI (ADR 0005). */
@Module
@InstallIn(SingletonComponent::class)
object ModuloDeCasosDeUso {
    @Provides
    fun obtenerModalidades(repositorio: RepositorioDeReglas): ObtenerModalidadesUseCase =
        ObtenerModalidadesUseCase(repositorio)

    // SP-04 · El adaptador de Google es único en la app; MainActivity se vincula a él.
    @Provides @Singleton
    fun obtenedorDeGoogle(): ObtenedorDeCredencialGoogle = ObtenedorDeCredencialGoogle(BuildConfig.GOOGLE_WEB_CLIENT_ID)

    @Provides
    fun iniciarSesion(
        generador: GeneradorDeNonce,
        hash: HashDeNonce,
        obtenedor: ObtenedorDeCredencialGoogle,
        repositorio: RepositorioDeSesion,
    ): IniciarSesionUseCase = IniciarSesionUseCase(generador, hash, obtenedor, repositorio)

    @Provides
    fun iniciarSesionConCorreo(repositorio: RepositorioDeSesion): IniciarSesionConCorreoUseCase = IniciarSesionConCorreoUseCase(repositorio)

    @Provides
    fun obtenerSesionActual(repositorio: RepositorioDeSesion): ObtenerSesionActualUseCase = ObtenerSesionActualUseCase(repositorio)

    // C-03 · P-2: cerrar sesión borra la marca de perfil confirmado (CP-177e).
    @Provides
    fun cerrarSesion(repositorio: RepositorioDeSesion, marca: MarcaDePerfilConfirmado): CerrarSesionUseCase =
        CerrarSesionUseCase(repositorio, marca)

    // C-03 · Perfil: candado de CA-7, creación todo o nada, precarga y fotos.
    @Provides
    fun hayQueCrearElPerfil(repositorio: RepositorioDePerfil, marca: MarcaDePerfilConfirmado): HayQueCrearElPerfilUseCase =
        HayQueCrearElPerfilUseCase(repositorio, marca)

    @Provides
    fun crearPerfil(
        procesador: ProcesadorDeFoto,
        repositorio: RepositorioDePerfil,
        marca: MarcaDePerfilConfirmado,
        reloj: RelojCivil,
    ): CrearPerfilUseCase = CrearPerfilUseCase(ValidadorDePerfil(), procesador, repositorio, marca, reloj)

    // C-05 · Fecha de nacimiento (gate de D-1) y tutela (ADR 0015).
    @Provides
    fun hayQuePedirLaFechaDeNacimiento(repositorio: RepositorioDePerfil, marca: MarcaDePerfilConfirmado): HayQuePedirLaFechaDeNacimientoUseCase =
        HayQuePedirLaFechaDeNacimientoUseCase(repositorio, marca)

    @Provides
    fun registrarFechaDeNacimiento(repositorio: RepositorioDePerfil, reloj: RelojCivil): RegistrarFechaDeNacimientoUseCase =
        RegistrarFechaDeNacimientoUseCase(ValidadorDeFechaDeNacimiento(), repositorio, reloj)

    @Provides
    fun obtenerPerfilPropio(repositorio: RepositorioDePerfil): ObtenerPerfilPropioUseCase = ObtenerPerfilPropioUseCase(repositorio)

    @Provides
    fun obtenerEstadoDelMenor(perfil: RepositorioDePerfil, tutela: RepositorioDeTutela, reloj: RelojCivil): ObtenerEstadoDelMenorUseCase =
        ObtenerEstadoDelMenorUseCase(perfil, tutela, reloj)

    @Provides
    fun obtenerMisVinculos(tutela: RepositorioDeTutela): ObtenerMisVinculosUseCase = ObtenerMisVinculosUseCase(tutela)

    @Provides
    fun generarCodigoDeVinculo(tutela: RepositorioDeTutela): GenerarCodigoDeVinculoUseCase = GenerarCodigoDeVinculoUseCase(tutela)

    @Provides
    fun vincularTutor(tutela: RepositorioDeTutela): VincularTutorUseCase = VincularTutorUseCase(tutela)

    @Provides
    fun autorizarMenor(tutela: RepositorioDeTutela): AutorizarMenorUseCase = AutorizarMenorUseCase(tutela)

    @Provides
    fun aprobarFotoDelMenor(tutela: RepositorioDeTutela): AprobarFotoDelMenorUseCase = AprobarFotoDelMenorUseCase(tutela)

    @Provides
    fun leerFotoDelMenor(tutela: RepositorioDeTutela, lector: LectorDeFotoDePerfil): LeerFotoDelMenorUseCase =
        LeerFotoDelMenorUseCase(tutela, LeerFotoDePerfilUseCase(lector))

    @Provides
    fun corregirFechaDelMenor(tutela: RepositorioDeTutela, reloj: RelojCivil): CorregirFechaDelMenorUseCase =
        CorregirFechaDelMenorUseCase(ValidadorDeFechaDeNacimiento(), tutela, reloj)

    @Provides
    fun precargarPerfil(): PrecargarPerfilUseCase = PrecargarPerfilUseCase()

    @Provides
    fun descargarFotoDePrecarga(descargador: DescargadorDeFotoDePrecarga): DescargarFotoDePrecargaUseCase =
        DescargarFotoDePrecargaUseCase(descargador)

    @Provides
    fun leerFotoDePerfil(lector: LectorDeFotoDePerfil): LeerFotoDePerfilUseCase = LeerFotoDePerfilUseCase(lector)

    // C-02 · Recuperación de contraseña (CA-2, D-7).
    @Provides
    fun pedirRecuperacion(repositorio: RepositorioDeRecuperacion): PedirRecuperacionDeContrasenaUseCase =
        PedirRecuperacionDeContrasenaUseCase(repositorio)

    @Provides
    fun confirmarRecuperacion(repositorio: RepositorioDeRecuperacion): ConfirmarRecuperacionDeContrasenaUseCase =
        ConfirmarRecuperacionDeContrasenaUseCase(repositorio)

    @Provides
    fun restablecerContrasena(repositorio: RepositorioDeRecuperacion): RestablecerContrasenaUseCase = RestablecerContrasenaUseCase(repositorio)

    @Provides
    fun cerrarRecuperacionAbandonada(repositorio: RepositorioDeRecuperacion, cerrarSesion: CerrarSesionUseCase): CerrarRecuperacionAbandonadaUseCase =
        CerrarRecuperacionAbandonadaUseCase(repositorio, cerrarSesion)

    // C-02 · §3.6: una sola preparación por proceso, antes de cualquier otra acción.
    @Provides @Singleton
    fun preparacionDelArranque(cerrarAbandonada: CerrarRecuperacionAbandonadaUseCase): PreparacionDelArranque =
        PreparacionDelArranque(cerrarAbandonada)

    // C-01 · Registro, verificación del correo y aviso de privacidad.
    @Provides
    fun registrarUsuario(repositorio: RepositorioDeRegistro): RegistrarUsuarioUseCase =
        RegistrarUsuarioUseCase(ValidadorDeRegistro(), repositorio)

    @Provides
    fun reenviarVerificacion(repositorio: RepositorioDeRegistro): ReenviarVerificacionUseCase = ReenviarVerificacionUseCase(repositorio)

    @Provides
    fun confirmarCorreo(repositorio: RepositorioDeRegistro): ConfirmarCorreoUseCase = ConfirmarCorreoUseCase(repositorio)

    @Provides
    fun aceptarAviso(repositorio: RepositorioDeConsentimiento): AceptarAvisoDePrivacidadUseCase = AceptarAvisoDePrivacidadUseCase(repositorio)

    @Provides
    fun consultarAviso(repositorio: RepositorioDeConsentimiento): ConsultarAvisoAceptadoUseCase = ConsultarAvisoAceptadoUseCase(repositorio)

    // H-6 · Con consentimiento previo, «No acepto» registra la revocación antes de cerrar la sesión.
    @Provides
    fun rechazarAviso(repositorio: RepositorioDeConsentimiento, cerrarSesion: CerrarSesionUseCase): RechazarAvisoDePrivacidadUseCase =
        RechazarAvisoDePrivacidadUseCase(repositorio, cerrarSesion)

    // H-6 · Al arrancar no se pide el aviso si llegó un enlace del correo: lo consulta el flujo del enlace.
    @Provides
    fun hayQuePedirElAvisoAlArrancar(
        obtenerSesionActual: ObtenerSesionActualUseCase,
        consultar: ConsultarAvisoAceptadoUseCase,
    ): HayQuePedirElAvisoAlArrancarUseCase = HayQuePedirElAvisoAlArrancarUseCase(obtenerSesionActual, consultar)
}
