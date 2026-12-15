package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.ResultadoDeVincular
import mx.rugbyapp.domain.cuentas.VincularTutorUseCase

/** C-05 · Estado de «Vincular» (§3.8; CP-225, CP-233, CP-234a, CP-234c). Espejo en iOS: Presentation/Cuentas/VincularViewModel.swift. */
sealed interface EstadoDeVincular {
    data object Editando : EstadoDeVincular
    data object Vinculando : EstadoDeVincular
    data class Vinculado(val resultado: ResultadoDeVincular) : EstadoDeVincular
    /** «Reintentar» manda el mismo código, que se conserva en memoria (CP-234c). */
    data class Error(val error: ErrorDeTutela) : EstadoDeVincular
}

/** C-05 · Sin lógica de negocio: normaliza y canjea con `VincularTutorUseCase`. Un doble toque manda una sola llamada. */
class VincularViewModel(private val vincular: VincularTutorUseCase) : ViewModel() {
    private val _codigo = MutableStateFlow("")
    val codigo: StateFlow<String> = _codigo.asStateFlow()
    private val _estado = MutableStateFlow<EstadoDeVincular>(EstadoDeVincular.Editando)
    val estado: StateFlow<EstadoDeVincular> = _estado.asStateFlow()

    fun cambiarCodigo(valor: String) { _codigo.value = valor }

    fun enviar() {
        if (_estado.value == EstadoDeVincular.Vinculando || _estado.value is EstadoDeVincular.Vinculado) return
        _estado.value = EstadoDeVincular.Vinculando
        val escrito = _codigo.value
        viewModelScope.launch {
            _estado.value = try {
                EstadoDeVincular.Vinculado(vincular.ejecutar(escrito))
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                EstadoDeVincular.Error(e as? ErrorDeTutela ?: ErrorDeTutela.Servidor)
            }
        }
    }

    fun reintentar() = enviar()
}
