package mx.rugbyapp.app.di

import android.content.Context
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton
import mx.rugbyapp.app.BuildConfig
import mx.rugbyapp.app.cuentas.EscenarioDePruebaDePerfil.Companion.conEscenario
import mx.rugbyapp.app.cuentas.ObtenedorDeCredencialGoogle
import mx.rugbyapp.app.cuentas.RepositorioDeSesionSinRastroDeGoogle
import mx.rugbyapp.data.cuentas.AlmacenDeMarcaDePerfil
import mx.rugbyapp.data.cuentas.AlmacenDeSesionCifrado
import mx.rugbyapp.data.cuentas.AlmacenSeguroDeSesion
import mx.rugbyapp.data.cuentas.ClienteSupabase
import mx.rugbyapp.data.cuentas.ConfiguracionDeSupabase
import mx.rugbyapp.data.cuentas.DescargadorDeFotoDeGoogle
import mx.rugbyapp.data.cuentas.GeneradorDeNonceSeguro
import mx.rugbyapp.data.cuentas.HashDeNonceSHA256
import mx.rugbyapp.data.cuentas.ProcesadorDeFotoAndroid
import mx.rugbyapp.data.cuentas.RepositorioDeConsentimientoSupabase
import mx.rugbyapp.data.cuentas.RepositorioDePerfilSupabase
import mx.rugbyapp.data.cuentas.RepositorioDeRecuperacionSupabase
import mx.rugbyapp.data.cuentas.RepositorioDeRegistroSupabase
import mx.rugbyapp.data.cuentas.RelojCivilDelSistema
import mx.rugbyapp.data.cuentas.RepositorioDeSesionSupabase
import mx.rugbyapp.data.cuentas.RepositorioDeTutelaSupabase
import mx.rugbyapp.data.rules.RepositorioDeReglasPorDefecto
import mx.rugbyapp.domain.cuentas.DescargadorDeFotoDePrecarga
import mx.rugbyapp.domain.cuentas.GeneradorDeNonce
import mx.rugbyapp.domain.cuentas.HashDeNonce
import mx.rugbyapp.domain.cuentas.LectorDeFotoDePerfil
import mx.rugbyapp.domain.cuentas.MarcaDePerfilConfirmado
import mx.rugbyapp.domain.cuentas.ProcesadorDeFoto
import mx.rugbyapp.domain.cuentas.RepositorioDeConsentimiento
import mx.rugbyapp.domain.cuentas.RepositorioDePerfil
import mx.rugbyapp.domain.cuentas.RepositorioDeRecuperacion
import mx.rugbyapp.domain.cuentas.RepositorioDeRegistro
import mx.rugbyapp.domain.cuentas.RelojCivil
import mx.rugbyapp.domain.cuentas.RepositorioDeSesion
import mx.rugbyapp.domain.cuentas.RepositorioDeTutela
import mx.rugbyapp.domain.rules.RepositorioDeReglas

/** Liga los puertos de Domain con sus implementaciones de :data (ADR 0005). Espejo de ContenedorDeDependencias en iOS. */
@Module
@InstallIn(SingletonComponent::class)
object ModuloDeDatos {
    @Provides @Singleton
    fun repositorioDeReglas(): RepositorioDeReglas = RepositorioDeReglasPorDefecto()

    // SP-04 · Sesión (ADR 0006 / ADR 0007). Las llaves llegan de local.properties por BuildConfig; vacías en CI.
    @Provides @Singleton
    fun almacenDeSesion(@ApplicationContext contexto: Context): AlmacenSeguroDeSesion = AlmacenDeSesionCifrado(contexto)

    // C-01 · Un solo cliente de Supabase (Auth + Postgrest) para toda la app (ADR 0006): sesión, registro y
    // consentimiento comparten la sesión y el code_verifier de PKCE en el mismo almacén cifrado.
    @Provides @Singleton
    fun clienteSupabase(almacen: AlmacenSeguroDeSesion): ClienteSupabase = ClienteSupabase(
        ConfiguracionDeSupabase(url = BuildConfig.SUPABASE_URL, anonKey = BuildConfig.SUPABASE_ANON_KEY),
        almacen,
    )

    // C-02 · CA-3: el decorador limpia también el estado de Credential Manager al cerrar sesión (SP-04 H-3).
    // C-03 · `conEscenario`: en Debug, las pruebas de UI de CP-177 pueden cambiar este puerto por un fake (sin red real).
    @Provides @Singleton
    fun repositorioDeSesion(cliente: ClienteSupabase, google: ObtenedorDeCredencialGoogle): RepositorioDeSesion =
        conEscenario<RepositorioDeSesion>(RepositorioDeSesionSinRastroDeGoogle(RepositorioDeSesionSupabase(cliente), google)) { it.sesion }

    @Provides @Singleton
    fun repositorioDeRecuperacion(cliente: ClienteSupabase): RepositorioDeRecuperacion = RepositorioDeRecuperacionSupabase(cliente)

    @Provides @Singleton
    fun repositorioDeRegistro(cliente: ClienteSupabase): RepositorioDeRegistro =
        conEscenario<RepositorioDeRegistro>(RepositorioDeRegistroSupabase(cliente)) { it.registro } // R-31 · CP-177f

    @Provides @Singleton
    fun repositorioDeConsentimiento(cliente: ClienteSupabase): RepositorioDeConsentimiento =
        conEscenario<RepositorioDeConsentimiento>(RepositorioDeConsentimientoSupabase(cliente)) { it.consentimiento }

    // C-03 · Perfil (ADR 0012), la marca de P-2 (solo el id del usuario, en DataStore) y las fotos.
    @Provides @Singleton
    fun repositorioDePerfilSupabase(cliente: ClienteSupabase): RepositorioDePerfilSupabase = RepositorioDePerfilSupabase(cliente)

    @Provides @Singleton
    fun repositorioDePerfil(real: RepositorioDePerfilSupabase): RepositorioDePerfil =
        conEscenario<RepositorioDePerfil>(real) { it.perfil }

    @Provides @Singleton
    fun lectorDeFotoDePerfil(real: RepositorioDePerfilSupabase): LectorDeFotoDePerfil =
        conEscenario<LectorDeFotoDePerfil>(real) { it.perfil }

    @Provides @Singleton
    fun marcaDePerfil(@ApplicationContext contexto: Context): MarcaDePerfilConfirmado =
        conEscenario<MarcaDePerfilConfirmado>(AlmacenDeMarcaDePerfil(contexto)) { it.marca }

    @Provides @Singleton
    fun descargadorDeFoto(): DescargadorDeFotoDePrecarga =
        conEscenario<DescargadorDeFotoDePrecarga>(DescargadorDeFotoDeGoogle()) { it.descargador }

    // C-05 · Tutela (ADR 0015) y el «hoy» de la CDMX (P-6).
    @Provides @Singleton
    fun repositorioDeTutela(cliente: ClienteSupabase): RepositorioDeTutela =
        conEscenario<RepositorioDeTutela>(RepositorioDeTutelaSupabase(cliente)) { it.tutela }

    @Provides @Singleton
    fun relojCivil(): RelojCivil = conEscenario<RelojCivil>(RelojCivilDelSistema()) { it.reloj }

    @Provides
    fun procesadorDeFoto(): ProcesadorDeFoto = ProcesadorDeFotoAndroid()

    @Provides
    fun generadorDeNonce(): GeneradorDeNonce = GeneradorDeNonceSeguro()

    @Provides
    fun hashDeNonce(): HashDeNonce = HashDeNonceSHA256()
}
