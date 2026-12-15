package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.AutorizarMenorUseCase
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.Vinculo

/** C-05 · Estado de «Autoriza a <nombre>» (D-11, §3.8; CP-227, CP-234a). Espejo en iOS: Presentation/Cuentas/AutorizarMenorViewModel.swift. */
sealed interface EstadoDeAutorizarMenor {
    data object Pendiente : EstadoDeAutorizarMenor
    data object Autorizando : EstadoDeAutorizarMenor
    /** Autorizado ahora o ya lo estaba (otro dispositivo): los dos llevan al Perfil del menor. */
    data object Autorizado : EstadoDeAutorizarMenor
    data class Error(val error: ErrorDeTutela) : EstadoDeAutorizarMenor
}

/** C-05 · Sin lógica de negocio: acepta el aviso vigente en nombre del menor con `AutorizarMenorUseCase`. */
class AutorizarMenorViewModel(val menor: Vinculo, private val autorizar: AutorizarMenorUseCase) : ViewModel() {
    private val _estado = MutableStateFlow<EstadoDeAutorizarMenor>(EstadoDeAutorizarMenor.Pendiente)
    val estado: StateFlow<EstadoDeAutorizarMenor> = _estado.asStateFlow()

    val titulo: String get() = "Autoriza a ${menor.nombre}"
    val boton: String get() = "Acepto en nombre de ${menor.nombre}"

    fun aceptar() {
        if (_estado.value == EstadoDeAutorizarMenor.Autorizando || _estado.value == EstadoDeAutorizarMenor.Autorizado) return
        _estado.value = EstadoDeAutorizarMenor.Autorizando
        viewModelScope.launch {
            _estado.value = try {
                autorizar.ejecutar(menor.otraPersonaId)
                EstadoDeAutorizarMenor.Autorizado
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                EstadoDeAutorizarMenor.Error(e as? ErrorDeTutela ?: ErrorDeTutela.Servidor)
            }
        }
    }
}
