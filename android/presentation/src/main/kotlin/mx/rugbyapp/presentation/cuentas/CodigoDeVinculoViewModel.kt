package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import java.time.ZoneId
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.CodigoGenerado
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.GenerarCodigoDeVinculoUseCase

/**
 * C-05 · Estado de «Código de vínculo» (§3.8; CP-224, CP-234b). El código no se guarda en el dispositivo: al volver se
 * pide otra vez al servidor, que devuelve el mismo si sigue vigente (P-11).
 * Espejo en iOS: Presentation/Cuentas/CodigoDeVinculoViewModel.swift.
 */
sealed interface EstadoDeCodigoDeVinculo {
    data object Cargando : EstadoDeCodigoDeVinculo
    data class Listo(val generado: CodigoGenerado) : EstadoDeCodigoDeVinculo
    data class Error(val error: ErrorDeTutela) : EstadoDeCodigoDeVinculo
}

class CodigoDeVinculoViewModel(
    private val generar: GenerarCodigoDeVinculoUseCase,
    /** El texto cambia si lo comparte el adulto o el menor. */
    val esAdulto: Boolean,
    private val zona: ZoneId = ZoneId.systemDefault(),
) : ViewModel() {
    private val _estado = MutableStateFlow<EstadoDeCodigoDeVinculo>(EstadoDeCodigoDeVinculo.Cargando)
    val estado: StateFlow<EstadoDeCodigoDeVinculo> = _estado.asStateFlow()
    private var pidiendo = false

    val codigo: String? get() = (_estado.value as? EstadoDeCodigoDeVinculo.Listo)?.generado?.codigo?.valor
    /** «Vence el <fecha y hora>» (CP-234b). */
    val vence: String? get() = (_estado.value as? EstadoDeCodigoDeVinculo.Listo)?.generado?.let { TextosDeTutela.vence(it.vence, zona) }
    val aviso: String get() = if (esAdulto) TextosDeTutela.COMPARTELO else TextosDeTutela.COMPARTELO_EL_MENOR

    fun cargar() {
        if (pidiendo) return
        pidiendo = true
        _estado.value = EstadoDeCodigoDeVinculo.Cargando
        viewModelScope.launch {
            _estado.value = try {
                EstadoDeCodigoDeVinculo.Listo(generar.ejecutar())
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                EstadoDeCodigoDeVinculo.Error(e as? ErrorDeTutela ?: ErrorDeTutela.Servidor)
            } finally {
                pidiendo = false
            }
        }
    }
}
