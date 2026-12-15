package mx.rugbyapp.presentation.cuentas

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import mx.rugbyapp.domain.cuentas.ErrorDePerfil

/**
 * C-05 · «Tu fecha de nacimiento» (gate de D-1, §3.8): no se puede saltar; la única salida es «Cerrar sesión».
 * Espejo en iOS: Presentation/Cuentas/FechaDeNacimientoView.swift.
 */
@Composable
fun FechaDeNacimientoScreen(viewModel: FechaDeNacimientoViewModel, cerrarSesion: () -> Unit, modifier: Modifier = Modifier) {
    val fecha by viewModel.fecha.collectAsStateWithLifecycle()
    val estado by viewModel.estado.collectAsStateWithLifecycle()
    BackHandler {} // no se puede saltar
    val errorDeLaFecha = (estado as? EstadoDeFechaDeNacimiento.Editando)?.error
        ?.takeIf { it != ErrorDePerfil.MenorDe13 }?.let(TextosDePerfil::mensajeDe)

    Column(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Text("Tu fecha de nacimiento", style = MaterialTheme.typography.headlineMedium)
        Text(TextosDeTutela.POR_QUE_LA_FECHA, modifier = Modifier.testTag("fecha.porQue"))
        CampoDeFechaDeNacimiento(fecha, viewModel.fechaPropuesta, errorDeLaFecha) { a, m, d -> viewModel.elegir(a, m, d) }
        if (viewModel.esMenorDe13) {
            Text(TextosDePerfil.MENOR_DE_13, color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("fecha.menorDe13"))
        }
        (estado as? EstadoDeFechaDeNacimiento.Error)?.let { actual ->
            Text(
                if (actual.error == ErrorDePerfil.SinConexion) TextosDeTutela.SIN_CONEXION_AL_GUARDAR_LA_FECHA else TextosDePerfil.mensajeDe(actual.error),
                color = MaterialTheme.colorScheme.error,
                modifier = Modifier.testTag("fecha.errorDeGuardado"),
            )
            OutlinedButton(onClick = viewModel::reintentar, modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("fecha.reintentar")) {
                Text("Reintentar")
            }
        }
        val guardando = estado == EstadoDeFechaDeNacimiento.Guardando
        Button(
            onClick = viewModel::guardar,
            enabled = !guardando,
            modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("fecha.guardar"),
        ) { if (guardando) CircularProgressIndicator() else Text("Guardar") }
        TextButton(onClick = cerrarSesion, modifier = Modifier.testTag("fecha.cerrarSesion")) { Text("Cerrar sesión") }
    }
}
