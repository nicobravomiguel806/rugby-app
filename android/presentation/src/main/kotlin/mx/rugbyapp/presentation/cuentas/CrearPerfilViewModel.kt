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
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.FotoOriginal
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.RelojCivil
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
    private val reloj: RelojCivil,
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
    /** C-05 · Obligatoria (D-1). Vive solo en memoria. */
    private val _fechaDeNacimiento = MutableStateFlow<FechaCivil?>(null)
    val fechaDeNacimiento: StateFlow<FechaCivil?> = _fechaDeNacimiento.asStateFlow()
    private val urlDeFotoPrecargada = precarga.urlDeFoto
    private val validador = ValidadorDePerfil()

    /** R-1 · Lo que propone «Usar esta fecha»: hoy − 18 años con el hoy de la CDMX. */
    val fechaPropuesta: FechaCivil get() = PropuestaDeFecha.desde(reloj.hoyEnMexico())

    /** C-05 · D-13: con una fecha de 13 a 17 años, Médico se quita con «Solo para mayores de 18». */
    val medicoPermitido: Boolean get() = validador.medicoPermitido(_fechaDeNacimiento.value, reloj.hoyEnMexico())

    /**
     * R-4 · «Médico · Solo para mayores de 18» con «Quitar Médico»: solo con una fecha elegida que da menor, o con el
     * error `MedicoMenorDeEdad`; no mientras no hay fecha.
     */
    val muestraAvisoDeMedicoSoloAdultos: Boolean get() =
        TipoDePerfil.MEDICO in _tipos.value &&
            ((_fechaDeNacimiento.value != null && !medicoPermitido) ||
                (_estado.value as? EstadoDeCrearPerfil.Editando)?.errores?.contains(ErrorDePerfil.MedicoMenorDeEdad) == true)

    /** C-05 · P-7: con menos de 13 se muestra el mensaje de C-10 y la salida «Cerrar sesión». */
    val esMenorDe13: Boolean get() = (_estado.value as? EstadoDeCrearPerfil.Editando)?.errores?.contains(ErrorDePerfil.MenorDe13) == true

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

    fun elegirFecha(anio: Int, mes: Int, dia: Int) {
        _fechaDeNacimiento.value = FechaCivil(anio, mes, dia)
        if (_estado.value is EstadoDeCrearPerfil.Editando) _estado.value = EstadoDeCrearPerfil.Editando()
    }

    /** C-05 · D-13: quitar el tipo Médico cuando la fecha da menos de 18. */
    fun quitarMedico() {
        _tipos.value = _tipos.value - TipoDePerfil.MEDICO
        (_estado.value as? EstadoDeCrearPerfil.Editando)?.let { actual ->
            _estado.value = EstadoDeCrearPerfil.Editando(actual.errores - ErrorDePerfil.MedicoMenorDeEdad)
        }
    }

    fun guardar() {
        if (_estado.value == EstadoDeCrearPerfil.Guardando) return
        val datos = DatosDePerfil(_nombre.value, _apellidos.value, _tipos.value, _foto.value, _fechaDeNacimiento.value)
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
