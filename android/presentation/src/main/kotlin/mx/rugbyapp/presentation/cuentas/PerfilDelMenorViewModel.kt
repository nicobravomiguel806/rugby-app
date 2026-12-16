package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.AprobarFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.CalculadoraDeEdad
import mx.rugbyapp.domain.cuentas.CorregirFechaDelMenorUseCase
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.EtapaDeEdad
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.FotoDelMenor
import mx.rugbyapp.domain.cuentas.LeerFotoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.RelojCivil
import mx.rugbyapp.domain.cuentas.Vinculo

/**
 * C-05 · Estado del «Perfil del menor» visto por su tutor vigente (§3.8; D-6, D-10, P-4, P-8; CP-231, CP-232).
 * H-1: muestra la foto actual del menor antes de «Aprobar foto» y aprueba esa misma (si cambió, avisa y la recarga).
 * La edad la calcula `CalculadoraDeEdad` con el «hoy» de la CDMX, nunca la Screen.
 * Espejo en iOS: Presentation/Cuentas/PerfilDelMenorViewModel.swift.
 */
sealed interface AccionDelPerfilDelMenor {
    data object Ninguna : AccionDelPerfilDelMenor
    data object EnCurso : AccionDelPerfilDelMenor
    data object FotoAprobada : AccionDelPerfilDelMenor
    data object FechaCorregida : AccionDelPerfilDelMenor
    /** P-8: con la fecha nueva cumple 18; la tutela terminó y ya no se ve su perfil. */
    data object TutelaTerminada : AccionDelPerfilDelMenor
    data class Error(val error: ErrorDeTutela) : AccionDelPerfilDelMenor
    data class ErrorDeFecha(val error: ErrorDePerfil) : AccionDelPerfilDelMenor
}

class PerfilDelMenorViewModel(
    menorInicial: Vinculo,
    private val aprobarFoto: AprobarFotoDelMenorUseCase,
    private val leerFoto: LeerFotoDelMenorUseCase,
    private val corregirFecha: CorregirFechaDelMenorUseCase,
    private val reloj: RelojCivil,
) : ViewModel() {
    private val _menor = MutableStateFlow(menorInicial)
    val menor: StateFlow<Vinculo> = _menor.asStateFlow()
    private val _accion = MutableStateFlow<AccionDelPerfilDelMenor>(AccionDelPerfilDelMenor.Ninguna)
    val accion: StateFlow<AccionDelPerfilDelMenor> = _accion.asStateFlow()
    /** H-1 · La foto que el tutor ve antes de «Aprobar foto»; se aprueba exactamente esta (su ruta). */
    private val _foto = MutableStateFlow<FotoDelMenor?>(null)
    val foto: StateFlow<FotoDelMenor?> = _foto.asStateFlow()
    private val calculadora = CalculadoraDeEdad()

    val nombreCompleto: String get() = "${_menor.value.nombre} ${_menor.value.apellidos}"
    /** «15 años». */
    val edad: String? get() = _menor.value.fechaDeNacimiento?.let { TextosDeTutela.edad(calculadora.edad(it, reloj.hoyEnMexico())) }
    val estado: String get() = TextosDeTutela.estadoDe(_menor.value.estado)

    /** R-1 · Lo que propone «Usar esta fecha»: hoy − 18 años con el hoy de la CDMX. */
    val fechaPropuesta: FechaCivil get() = PropuestaDeFecha.desde(reloj.hoyEnMexico())

    /** P-8: si la fecha nueva lo hace adulto, la App pide confirmar antes (la tutela termina). */
    fun terminaLaTutela(fecha: FechaCivil) = calculadora.etapa(fecha, reloj.hoyEnMexico()) == EtapaDeEdad.ADULTO

    /** Solo se aprueba una foto que esté a la vista (H-1). */
    val puedeAprobarFoto: Boolean get() = _foto.value != null

    fun cargarFoto() {
        viewModelScope.launch { _foto.value = leerFoto.ejecutar(_menor.value.otraPersonaId) }
    }

    fun aprobarLaFoto() {
        if (_accion.value == AccionDelPerfilDelMenor.EnCurso) return
        val vista = _foto.value ?: return
        _accion.value = AccionDelPerfilDelMenor.EnCurso
        viewModelScope.launch {
            _accion.value = try {
                aprobarFoto.ejecutar(_menor.value.otraPersonaId, vista.ruta)
                AccionDelPerfilDelMenor.FotoAprobada
            } catch (e: CancellationException) {
                throw e
            } catch (e: ErrorDeTutela.FotoCambio) {
                _foto.value = leerFoto.ejecutar(_menor.value.otraPersonaId)
                AccionDelPerfilDelMenor.Error(e)
            } catch (e: Exception) {
                AccionDelPerfilDelMenor.Error(e as? ErrorDeTutela ?: ErrorDeTutela.Servidor)
            }
        }
    }

    fun corregir(fecha: FechaCivil) {
        if (_accion.value == AccionDelPerfilDelMenor.EnCurso) return
        _accion.value = AccionDelPerfilDelMenor.EnCurso
        viewModelScope.launch {
            _accion.value = try {
                corregirFecha.ejecutar(_menor.value.otraPersonaId, fecha)
                val termina = terminaLaTutela(fecha)
                _menor.value = _menor.value.copy(
                    estado = if (termina) EstadoDelVinculo.TERMINADO else _menor.value.estado,
                    fechaDeNacimiento = if (termina) null else fecha,
                )
                if (termina) AccionDelPerfilDelMenor.TutelaTerminada else AccionDelPerfilDelMenor.FechaCorregida
            } catch (e: CancellationException) {
                throw e
            } catch (e: ErrorDePerfil) {
                AccionDelPerfilDelMenor.ErrorDeFecha(e)
            } catch (e: Exception) {
                AccionDelPerfilDelMenor.Error(e as? ErrorDeTutela ?: ErrorDeTutela.Servidor)
            }
        }
    }
}
