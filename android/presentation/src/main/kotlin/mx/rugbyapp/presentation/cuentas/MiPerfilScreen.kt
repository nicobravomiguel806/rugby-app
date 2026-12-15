package mx.rugbyapp.presentation.cuentas

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AssistChip
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle

/**
 * C-03 · «Mi perfil» simplificado (P-6): foto, nombre y chips de tipos; sin liga, sin «Siguientes pasos» y sin barra de
 * pestañas. «Continuar» lleva a Inicio. Espejo en iOS: Presentation/Cuentas/MiPerfilView.swift.
 * C-05 · `vincular` abre «Mis vínculos» (§3.8).
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MiPerfilScreen(viewModel: MiPerfilViewModel, continuar: () -> Unit, modifier: Modifier = Modifier, vincular: () -> Unit = {}) {
    val foto by viewModel.foto.collectAsStateWithLifecycle()
    viewModel.estadoDelMenor.collectAsStateWithLifecycle().value // recompone el aviso del menor (C-05)
    LaunchedEffect(Unit) {
        viewModel.cargarFoto()
        viewModel.cargarEstadoDelMenor()
    }
    BackHandler(onBack = continuar)

    Column(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text("Mi perfil", style = MaterialTheme.typography.headlineMedium)
        FotoRedonda(foto, 120)
        Text(
            viewModel.nombreCompleto,
            style = MaterialTheme.typography.headlineSmall,
            textAlign = TextAlign.Center,
            modifier = Modifier.testTag("miPerfil.nombre"),
        )
        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            viewModel.tipos.forEach { tipo ->
                AssistChip(onClick = {}, label = { Text(TextosDePerfil.nombreDe(tipo)) }, modifier = Modifier.testTag("miPerfil.tipo.${tipo.valorCrudo}"))
            }
        }
        // C-05 · §3.8: aviso del menor sin tutor y la fila para vincularse.
        viewModel.avisoDelMenor?.let { Text(it, textAlign = TextAlign.Center, modifier = Modifier.testTag("miPerfil.avisoDelMenor")) }
        viewModel.filaDeVincular?.let { fila ->
            OutlinedButton(
                onClick = vincular,
                modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("miPerfil.vincular"),
            ) { Text(fila) }
        }
        Button(
            onClick = continuar,
            modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("miPerfil.continuar"),
        ) { Text("Continuar") }
    }
}
