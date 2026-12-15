package mx.rugbyapp.presentation.cuentas

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset
import mx.rugbyapp.domain.cuentas.FechaCivil

/**
 * R-1 · La fecha que propone «Usar esta fecha»: hoy − 18 años, con el «hoy» de la CDMX que da `RelojCivil` (nunca el
 * del dispositivo). Sin 29 de febrero ese año, el 28 (ya cumplió 18).
 */
internal object PropuestaDeFecha {
    fun desde(hoy: FechaCivil): FechaCivil {
        val anio = hoy.anio - 18
        return FechaCivil(anio, hoy.mes, minOf(hoy.dia, FechaCivil.diasDelMes(hoy.mes, anio)))
    }
}

/**
 * C-05 · Selector de la fecha de nacimiento (D-1). Solo traduce el día del calendario que eligió la persona a
 * `FechaCivil`; la validación la hace Domain. «Usar esta fecha» toma `fechaPropuesta`, que da el ViewModel desde el
 * reloj de la CDMX (R-1). Espejo en iOS: Presentation/Cuentas/CampoDeFechaDeNacimiento.swift.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun CampoDeFechaDeNacimiento(fecha: FechaCivil?, fechaPropuesta: FechaCivil, error: String?, elegir: (Int, Int, Int) -> Unit) {
    val propuesta = remember(fechaPropuesta) { LocalDate.of(fechaPropuesta.anio, fechaPropuesta.mes, fechaPropuesta.dia) }
    var abierto by remember { mutableStateOf(false) }
    val estado = rememberDatePickerState(
        initialSelectedDateMillis = propuesta.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli(),
    )
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Fecha de nacimiento", style = MaterialTheme.typography.titleSmall)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedButton(onClick = { abierto = true }, modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("fecha.selector")) {
                Text(fecha?.toString() ?: "Elegir fecha")
            }
            if (fecha == null) {
                TextButton(
                    onClick = { elegir(propuesta.year, propuesta.monthValue, propuesta.dayOfMonth) },
                    modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("fecha.usar"),
                ) { Text("Usar ${propuesta}") }
            }
        }
        error?.let { Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall, modifier = Modifier.testTag("fecha.error")) }
    }
    if (abierto) {
        DatePickerDialog(
            onDismissRequest = { abierto = false },
            confirmButton = {
                TextButton(onClick = {
                    estado.selectedDateMillis?.let {
                        val dia = Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()
                        elegir(dia.year, dia.monthValue, dia.dayOfMonth)
                    }
                    abierto = false
                }) { Text("Aceptar") }
            },
            dismissButton = { TextButton(onClick = { abierto = false }) { Text("Cancelar") } },
        ) { DatePicker(state = estado) }
    }
}
