package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.CalculadoraDeEdad
import mx.rugbyapp.domain.cuentas.EstadoDelMenor
import mx.rugbyapp.domain.cuentas.EtapaDeEdad
import mx.rugbyapp.domain.cuentas.LeerFotoDePerfilUseCase
import mx.rugbyapp.domain.cuentas.ObtenerEstadoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.RelojCivil
import mx.rugbyapp.domain.cuentas.TipoDePerfil

/**
 * C-03 · «Mi perfil» simplificado (P-6): foto, nombre y tipos. La foto se descarga con la sesión (CA-6).
 * C-05 · Suma la fila «Vincular a mi hijo» (adulto) o «Vincular a mi tutor» (menor) y, para el menor sin tutor, el aviso
 * de que funciona como Fan (§3.8). La etapa la da `CalculadoraDeEdad` con el «hoy» de la CDMX (P-6: sin fecha = menor).
 * Espejo en iOS: Presentation/Cuentas/MiPerfilViewModel.swift.
 */
class MiPerfilViewModel(
    val perfil: Perfil,
    private val leerFoto: LeerFotoDePerfilUseCase,
    private val reloj: RelojCivil? = null,
    private val obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase? = null,
) : ViewModel() {
    private val _foto = MutableStateFlow<ByteArray?>(null)
    val foto: StateFlow<ByteArray?> = _foto.asStateFlow()
    private val _estadoDelMenor = MutableStateFlow<EstadoDelMenor?>(null)
    val estadoDelMenor: StateFlow<EstadoDelMenor?> = _estadoDelMenor.asStateFlow()

    val nombreCompleto: String get() = "${perfil.nombre} ${perfil.apellidos}"
    /** En el orden fijo de los chips. */
    val tipos: List<TipoDePerfil> get() = TipoDePerfil.ordenParaMostrar.filter { it in perfil.tipos }

    /** C-05 · `null` si la App no conectó la tutela (pruebas de C-03). */
    val esAdulto: Boolean? get() = reloj?.let { CalculadoraDeEdad().etapa(perfil.fechaDeNacimiento, it.hoyEnMexico()) == EtapaDeEdad.ADULTO }
    val filaDeVincular: String? get() = esAdulto?.let(TextosDeTutela::vincular)
    val avisoDelMenor: String? get() = if (_estadoDelMenor.value == EstadoDelMenor.SIN_TUTOR) TextosDeTutela.MENOR_SIN_TUTOR else null

    fun cargarFoto() {
        val ruta = perfil.rutaDeFoto ?: return
        if (_foto.value != null) return
        viewModelScope.launch { _foto.value = leerFoto.ejecutar(ruta) }
    }

    /** C-05 · Del servidor (D-12); sin red no se muestra el aviso. */
    fun cargarEstadoDelMenor() {
        val obtener = obtenerEstadoDelMenor ?: return
        if (esAdulto != false) return
        viewModelScope.launch {
            _estadoDelMenor.value = try {
                obtener.ejecutar()
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                null
            }
        }
    }
}
