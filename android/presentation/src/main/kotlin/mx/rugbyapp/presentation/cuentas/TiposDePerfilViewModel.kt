package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import mx.rugbyapp.domain.cuentas.DatosDePerfil
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil
import mx.rugbyapp.domain.cuentas.ValidadorDePerfil

/**
 * C-03 · «¿Cómo participas?» (CA-1, CA-2, CA-3; §3.8). Fan viene marcado y se puede desmarcar si se elige otro tipo.
 * Sin lógica de negocio: la regla «al menos un tipo» la da `ValidadorDePerfil`.
 * Espejo en iOS: Presentation/Cuentas/TiposDePerfilViewModel.swift.
 */
class TiposDePerfilViewModel(tiposIniciales: Set<TipoDePerfil>) : ViewModel() {
    private val _tipos = MutableStateFlow(tiposIniciales)
    val tipos: StateFlow<Set<TipoDePerfil>> = _tipos.asStateFlow()
    private val _error = MutableStateFlow<ErrorDePerfil?>(null)
    val error: StateFlow<ErrorDePerfil?> = _error.asStateFlow()
    /** Todos los tipos, también Médico y Árbitro: son declarativos (CA-3). */
    val opciones: List<TipoDePerfil> = TipoDePerfil.ordenParaMostrar

    private val validador = ValidadorDePerfil()

    fun alternar(tipo: TipoDePerfil) {
        _tipos.value = if (tipo in _tipos.value) _tipos.value - tipo else _tipos.value + tipo
        if (_tipos.value.isNotEmpty()) _error.value = null
    }

    /** `true` si se puede pasar a los datos; si no, publica `SinTipos` (CA-2). */
    fun continuar(): Boolean {
        val sinTipos = ErrorDePerfil.SinTipos in validador.validar(DatosDePerfil("", "", _tipos.value))
        _error.value = if (sinTipos) ErrorDePerfil.SinTipos else null
        return !sinTipos
    }
}
