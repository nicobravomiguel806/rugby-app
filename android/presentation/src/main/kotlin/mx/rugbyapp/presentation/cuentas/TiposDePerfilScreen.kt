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
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle

/**
 * C-03 · «¿Cómo participas?» (§3.8, P-6; Figma pendiente de actualizar). Fan marcado; Médico sin candado (CA-3).
 * Sin perfil no se entra a la app (CA-7): «Atrás» no sale; la única salida es «Cerrar sesión».
 * Espejo en iOS: Presentation/Cuentas/TiposDePerfilView.swift.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun TiposDePerfilScreen(
    viewModel: TiposDePerfilViewModel,
    continuar: () -> Unit,
    cerrarSesion: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tipos by viewModel.tipos.collectAsStateWithLifecycle()
    val error by viewModel.error.collectAsStateWithLifecycle()
    BackHandler {} // CA-7: sin perfil no se entra

    Column(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        TextButton(onClick = cerrarSesion, modifier = Modifier.testTag("perfil.cerrarSesion")) { Text("Cerrar sesión") }
        Text("¿Cómo participas?", style = MaterialTheme.typography.headlineMedium)
        Text("Elige uno o varios. Puedes cambiar Fan por otro tipo.")
        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            viewModel.opciones.forEach { tipo ->
                FilterChip(
                    selected = tipo in tipos,
                    onClick = { viewModel.alternar(tipo) },
                    label = { Text(TextosDePerfil.nombreDe(tipo)) },
                    modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("tipos.${tipo.valorCrudo}"),
                )
            }
        }
        Text(
            "Los tipos no dan permisos: los permisos llegan cuando un equipo o un administrador te valida.",
            style = MaterialTheme.typography.bodySmall,
        )
        error?.let {
            Text(TextosDePerfil.mensajeDe(it), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("tipos.error"))
        }
        Button(
            onClick = { if (viewModel.continuar()) continuar() },
            modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("tipos.continuar"),
        ) { Text("Continuar") }
    }
}
