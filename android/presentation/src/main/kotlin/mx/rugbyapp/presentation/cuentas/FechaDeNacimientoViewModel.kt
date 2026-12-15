package mx.rugbyapp.presentation.cuentas

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.RegistrarFechaDeNacimientoUseCase
import mx.rugbyapp.domain.cuentas.RelojCivil

/** C-05 · Estado de «Tu fecha de nacimiento» (gate de D-1, §3.8). Espejo en iOS: Presentation/Cuentas/FechaDeNacimientoViewModel.swift. */
sealed interface EstadoDeFechaDeNacimiento {
    data class Editando(val error: ErrorDePerfil? = null) : EstadoDeFechaDeNacimiento
    data object Guardando : EstadoDeFechaDeNacimiento
    /** Guardada, o ya la había guardado otro dispositivo (la App vuelve a leer el perfil, §3.6). */
    data object Guardada : EstadoDeFechaDeNacimiento
    /** Sin red o error del servidor: «Reintentar» conserva la fecha elegida. */
    data class Error(val error: ErrorDePerfil) : EstadoDeFechaDeNacimiento
}

/** C-05 · Sin lógica de negocio: valida y guarda con `RegistrarFechaDeNacimientoUseCase`. La fecha vive solo en memoria. */
class FechaDeNacimientoViewModel(
    private val registrar: RegistrarFechaDeNacimientoUseCase,
    private val reloj: RelojCivil,
) : ViewModel() {
    /** R-1 · Lo que propone «Usar esta fecha»: hoy − 18 años con el hoy de la CDMX. */
    val fechaPropuesta: FechaCivil get() = PropuestaDeFecha.desde(reloj.hoyEnMexico())

    private val _fecha = MutableStateFlow<FechaCivil?>(null)
    val fecha: StateFlow<FechaCivil?> = _fecha.asStateFlow()
    private val _estado = MutableStateFlow<EstadoDeFechaDeNacimiento>(EstadoDeFechaDeNacimiento.Editando())
    val estado: StateFlow<EstadoDeFechaDeNacimiento> = _estado.asStateFlow()

    /** P-7: con menos de 13 la pantalla muestra el mensaje de C-10 y la salida «Cerrar sesión». */
    val esMenorDe13: Boolean get() = _estado.value == EstadoDeFechaDeNacimiento.Editando(ErrorDePerfil.MenorDe13)

    fun elegir(anio: Int, mes: Int, dia: Int) {
        _fecha.value = FechaCivil(anio, mes, dia)
        if (_estado.value is EstadoDeFechaDeNacimiento.Editando) _estado.value = EstadoDeFechaDeNacimiento.Editando()
    }

    fun guardar() {
        val actual = _estado.value
        if (actual == EstadoDeFechaDeNacimiento.Guardando || actual == EstadoDeFechaDeNacimiento.Guardada) return
        _estado.value = EstadoDeFechaDeNacimiento.Guardando
        val fecha = _fecha.value
        viewModelScope.launch {
            _estado.value = try {
                registrar.ejecutar(fecha)
                EstadoDeFechaDeNacimiento.Guardada
            } catch (e: CancellationException) {
                throw e
            } catch (e: ErrorDePerfil) {
                when (e) {
                    ErrorDePerfil.FechaObligatoria, ErrorDePerfil.FechaFutura, ErrorDePerfil.FechaFueraDeRango,
                    ErrorDePerfil.MenorDe13 -> EstadoDeFechaDeNacimiento.Editando(e)
                    ErrorDePerfil.FechaYaRegistrada -> EstadoDeFechaDeNacimiento.Guardada
                    else -> EstadoDeFechaDeNacimiento.Error(e)
                }
            } catch (e: Exception) {
                EstadoDeFechaDeNacimiento.Error(ErrorDePerfil.Desconocido)
            }
        }
    }

    fun reintentar() = guardar()
}
