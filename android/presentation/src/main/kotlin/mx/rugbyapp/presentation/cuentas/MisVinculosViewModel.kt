package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelMenor
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.ObtenerEstadoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.ObtenerMisVinculosUseCase
import mx.rugbyapp.domain.cuentas.RolEnVinculo
import mx.rugbyapp.domain.cuentas.Vinculo

/** C-05 · Estado de «Mis vínculos» (§3.8; CP-017, CP-229, CP-234d). Espejo en iOS: Presentation/Cuentas/MisVinculosViewModel.swift. */
sealed interface EstadoDeMisVinculos {
    data object Cargando : EstadoDeMisVinculos
    data class Listo(val vinculos: List<Vinculo>) : EstadoDeMisVinculos
    data class Error(val error: ErrorDeTutela) : EstadoDeMisVinculos
}

/** C-05 · Se consulta al servidor cada vez (D-12). */
class MisVinculosViewModel(
    private val obtener: ObtenerMisVinculosUseCase,
    private val obtenerEstadoDelMenor: ObtenerEstadoDelMenorUseCase,
    val esAdulto: Boolean,
) : ViewModel() {
    private val _estado = MutableStateFlow<EstadoDeMisVinculos>(EstadoDeMisVinculos.Cargando)
    val estado: StateFlow<EstadoDeMisVinculos> = _estado.asStateFlow()
    /** `SIN_TUTOR` muestra el aviso de que funciona como Fan (D-5). */
    private val _estadoDelMenor = MutableStateFlow<EstadoDelMenor?>(null)
    val estadoDelMenor: StateFlow<EstadoDelMenor?> = _estadoDelMenor.asStateFlow()

    val titulo: String get() = TextosDeTutela.vincular(esAdulto)
    val avisoDelMenor: String? get() = if (_estadoDelMenor.value == EstadoDelMenor.SIN_TUTOR) TextosDeTutela.MENOR_SIN_TUTOR else null
    val vinculos: List<Vinculo> get() = (_estado.value as? EstadoDeMisVinculos.Listo)?.vinculos.orEmpty()

    fun descripcionDe(vinculo: Vinculo) = TextosDeTutela.descripcionDe(vinculo)

    /** Del lado del tutor, un vínculo vigente abre el Perfil del menor (o la autorización si falta). */
    fun sePuedeAbrir(vinculo: Vinculo) = vinculo.rol == RolEnVinculo.SOY_TUTOR && vinculo.estado != EstadoDelVinculo.TERMINADO

    fun cargar() {
        _estado.value = EstadoDeMisVinculos.Cargando
        viewModelScope.launch {
            _estado.value = try {
                EstadoDeMisVinculos.Listo(obtener.ejecutar())
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                EstadoDeMisVinculos.Error(e as? ErrorDeTutela ?: ErrorDeTutela.Servidor)
            }
            _estadoDelMenor.value = if (esAdulto) EstadoDelMenor.NO_APLICA else try {
                obtenerEstadoDelMenor.ejecutar()
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                null
            }
        }
    }
}
