package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.LeerFotoDePerfilUseCase
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil

/**
 * C-03 · «Mi perfil» simplificado (P-6): foto, nombre y tipos. La foto se descarga con la sesión (CA-6).
 * Espejo en iOS: Presentation/Cuentas/MiPerfilViewModel.swift.
 */
class MiPerfilViewModel(val perfil: Perfil, private val leerFoto: LeerFotoDePerfilUseCase) : ViewModel() {
    private val _foto = MutableStateFlow<ByteArray?>(null)
    val foto: StateFlow<ByteArray?> = _foto.asStateFlow()

    val nombreCompleto: String get() = "${perfil.nombre} ${perfil.apellidos}"
    /** En el orden fijo de los chips. */
    val tipos: List<TipoDePerfil> get() = TipoDePerfil.ordenParaMostrar.filter { it in perfil.tipos }

    fun cargarFoto() {
        val ruta = perfil.rutaDeFoto ?: return
        if (_foto.value != null) return
        viewModelScope.launch { _foto.value = leerFoto.ejecutar(ruta) }
    }
}
