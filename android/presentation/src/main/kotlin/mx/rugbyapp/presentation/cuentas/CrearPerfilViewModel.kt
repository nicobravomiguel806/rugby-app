package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.CrearPerfilUseCase
import mx.rugbyapp.domain.cuentas.DatosDePerfil
import mx.rugbyapp.domain.cuentas.DatosDePerfilPrecargados
import mx.rugbyapp.domain.cuentas.DescargarFotoDePrecargaUseCase
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.ErroresDeValidacionDePerfil
import mx.rugbyapp.domain.cuentas.FotoOriginal
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.ResultadoDeCrearPerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil
import mx.rugbyapp.domain.cuentas.ValidadorDePerfil

/** C-03 · Estado de «Crea tu perfil» (CA-4, CA-5, CA-8, CA-9). Espejo en iOS: Presentation/Cuentas/CrearPerfilViewModel.swift. */
sealed interface EstadoDeCrearPerfil {
    data class Editando(val errores: List<ErrorDePerfil> = emptyList()) : EstadoDeCrearPerfil
    data object Guardando : EstadoDeCrearPerfil
    /** Creado o ya existente (otro dispositivo, CA-9): la App muestra «Mi perfil». */
    data class Guardado(val perfil: Perfil) : EstadoDeCrearPerfil
    /** CA-8: no quedó nada a medias; «Reintentar» repite con lo mismo que se llenó. */
    data class Error(val error: ErrorDePerfil) : EstadoDeCrearPerfil
}

/**
 * C-03 · Sin lógica de negocio: llama a CrearPerfilUseCase y publica el estado. Lo llenado (tipos, nombre, apellidos y la
 * foto) vive solo en memoria (§3.6).
 */
class CrearPerfilViewModel(
    private val crear: CrearPerfilUseCase,
    private val descargarPrecarga: DescargarFotoDePrecargaUseCase,
    precarga: DatosDePerfilPrecargados,
) : ViewModel() {
    private val _nombre = MutableStateFlow(precarga.nombre)
    val nombre: StateFlow<String> = _nombre.asStateFlow()
    private val _apellidos = MutableStateFlow(precarga.apellidos)
    val apellidos: StateFlow<String> = _apellidos.asStateFlow()
    /** Los del paso «¿Cómo participas?». */
    private val _tipos = MutableStateFlow(precarga.tipos)
    val tipos: StateFlow<Set<TipoDePerfil>> = _tipos.asStateFlow()
    private val _foto = MutableStateFlow<FotoOriginal?>(null)
    val foto: StateFlow<FotoOriginal?> = _foto.asStateFlow()
    private val _estado = MutableStateFlow<EstadoDeCrearPerfil>(EstadoDeCrearPerfil.Editando())
    val estado: StateFlow<EstadoDeCrearPerfil> = _estado.asStateFlow()
    private val urlDeFotoPrecargada = precarga.urlDeFoto

    /** CA-5: «Obligatoria» u «Opcional» junto a la foto. */
    val fotoEsObligatoria: Boolean get() = ValidadorDePerfil.fotoEsObligatoria(_tipos.value)

    fun cambiarNombre(valor: String) { _nombre.value = valor }
    fun cambiarApellidos(valor: String) { _apellidos.value = valor }
    fun cambiarTipos(tipos: Set<TipoDePerfil>) { _tipos.value = tipos }

    /** CA-4: la foto de Google, si la hay. Sin red queda vacía y no bloquea (§3.6). */
    fun cargarFotoDePrecarga() {
        if (_foto.value != null) return
        viewModelScope.launch {
            val precargada = descargarPrecarga.ejecutar(urlDeFotoPrecargada) ?: return@launch
            if (_foto.value == null) _foto.value = precargada
        }
    }

    fun elegirFoto(bytes: ByteArray) {
        _foto.value = FotoOriginal(bytes)
        if (_estado.value is EstadoDeCrearPerfil.Editando) _estado.value = EstadoDeCrearPerfil.Editando()
    }

    fun quitarFoto() { _foto.value = null }

    fun guardar() {
        if (_estado.value == EstadoDeCrearPerfil.Guardando) return
        val datos = DatosDePerfil(_nombre.value, _apellidos.value, _tipos.value, _foto.value)
        _estado.value = EstadoDeCrearPerfil.Guardando
        viewModelScope.launch {
            _estado.value = try {
                when (val resultado = crear.ejecutar(datos)) {
                    is ResultadoDeCrearPerfil.Creado -> EstadoDeCrearPerfil.Guardado(resultado.perfil)
                    is ResultadoDeCrearPerfil.YaExistia -> EstadoDeCrearPerfil.Guardado(resultado.perfil)
                }
            } catch (e: CancellationException) {
                throw e
            } catch (e: ErroresDeValidacionDePerfil) {
                EstadoDeCrearPerfil.Editando(e.errores)
            } catch (e: Exception) {
                EstadoDeCrearPerfil.Error(e as? ErrorDePerfil ?: ErrorDePerfil.Desconocido)
            }
        }
    }

    /** CA-8: repite con lo mismo que se llenó (la RPC es idempotente, CP-173f). */
    fun reintentar() = guardar()
}
