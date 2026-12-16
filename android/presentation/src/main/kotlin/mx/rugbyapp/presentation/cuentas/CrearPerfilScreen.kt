package mx.rugbyapp.presentation.cuentas

import android.graphics.BitmapFactory
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil

/**
 * C-03 · «Crea tu perfil» (§3.8): foto con «Obligatoria» u «Opcional» según los tipos, Nombre y Apellidos (precargados con
 * Google), «Guardar perfil» y, si falla, el mensaje de CA-8 con «Reintentar». El Photo Picker de AndroidX no pide
 * permiso de galería. Espejo en iOS: Presentation/Cuentas/CrearPerfilView.swift.
 */
@Composable
fun CrearPerfilScreen(viewModel: CrearPerfilViewModel, modifier: Modifier = Modifier, cerrarSesion: () -> Unit = {}) {
    val nombre by viewModel.nombre.collectAsStateWithLifecycle()
    val apellidos by viewModel.apellidos.collectAsStateWithLifecycle()
    val foto by viewModel.foto.collectAsStateWithLifecycle()
    val estado by viewModel.estado.collectAsStateWithLifecycle()
    val fechaDeNacimiento by viewModel.fechaDeNacimiento.collectAsStateWithLifecycle()
    val tipos by viewModel.tipos.collectAsStateWithLifecycle() // recompone «Obligatoria» u «Opcional»
    val errores = (estado as? EstadoDeCrearPerfil.Editando)?.errores.orEmpty()
    val guardando = estado == EstadoDeCrearPerfil.Guardando
    val contexto = LocalContext.current
    val selector = rememberLauncherForActivityResult(PickVisualMedia()) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        contexto.contentResolver.openInputStream(uri)?.use { it.readBytes() }?.let(viewModel::elegirFoto)
    }
    LaunchedEffect(Unit) { viewModel.cargarFotoDePrecarga() }
    fun error(tipo: ErrorDePerfil) = if (tipo in errores) TextosDePerfil.mensajeDe(tipo) else null

    Column(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text("Crea tu perfil", style = MaterialTheme.typography.headlineMedium)
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            FotoRedonda(foto?.bytes, 112)
            Text(
                if (viewModel.fotoEsObligatoria) "Foto · Obligatoria" else "Foto · Opcional",
                style = MaterialTheme.typography.titleSmall,
                modifier = Modifier.testTag("perfil.foto.requisito"),
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(
                    onClick = { selector.launch(PickVisualMediaRequest(PickVisualMedia.ImageOnly)) },
                    modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("perfil.foto.elegir"),
                ) { Text(if (foto == null) "Elegir foto" else "Cambiar foto") }
                if (foto != null) {
                    TextButton(onClick = viewModel::quitarFoto, modifier = Modifier.defaultMinSize(minHeight = 48.dp)) { Text("Quitar") }
                }
            }
            Text(
                "Se recorta en un cuadrado y se le quitan los datos de ubicación antes de subirla.",
                style = MaterialTheme.typography.bodySmall,
                textAlign = TextAlign.Center,
            )
            listOf(ErrorDePerfil.FotoObligatoria, ErrorDePerfil.FotoDemasiadoGrande, ErrorDePerfil.FormatoNoAdmitido).forEach { tipo ->
                error(tipo)?.let {
                    Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall, modifier = Modifier.testTag("perfil.foto.error"))
                }
            }
        }
        OutlinedTextField(
            value = nombre,
            onValueChange = viewModel::cambiarNombre,
            label = { Text("Nombre") },
            isError = error(ErrorDePerfil.NombreInvalido) != null,
            supportingText = error(ErrorDePerfil.NombreInvalido)?.let { { Text(it) } },
            singleLine = true,
            modifier = Modifier.fillMaxWidth().testTag("perfil.nombre"),
        )
        OutlinedTextField(
            value = apellidos,
            onValueChange = viewModel::cambiarApellidos,
            label = { Text("Apellidos") },
            isError = error(ErrorDePerfil.ApellidosInvalidos) != null,
            supportingText = error(ErrorDePerfil.ApellidosInvalidos)?.let { { Text(it) } },
            singleLine = true,
            modifier = Modifier.fillMaxWidth().testTag("perfil.apellidos"),
        )
        error(ErrorDePerfil.SinTipos)?.let { Text(it, color = MaterialTheme.colorScheme.error) }
        // C-05 · Fecha de nacimiento (D-1), menos de 13 (P-7) y Médico solo para adultos (D-13).
        CampoDeFechaDeNacimiento(
            fechaDeNacimiento,
            viewModel.fechaPropuesta,
            listOf(ErrorDePerfil.FechaObligatoria, ErrorDePerfil.FechaFutura, ErrorDePerfil.FechaFueraDeRango).firstNotNullOfOrNull(::error),
        ) { a, m, d -> viewModel.elegirFecha(a, m, d) }
        if (viewModel.esMenorDe13) {
            Text(TextosDePerfil.MENOR_DE_13, color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("perfil.menorDe13"))
            TextButton(onClick = cerrarSesion, modifier = Modifier.testTag("perfil.menorDe13.cerrarSesion")) { Text("Cerrar sesión") }
        }
        // Leer `tipos` aquí mantiene la recomposición al cambiar los tipos (R-4: la regla vive en el VM).
        if (TipoDePerfil.MEDICO in tipos && viewModel.muestraAvisoDeMedicoSoloAdultos) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Médico · Solo para mayores de 18", color = MaterialTheme.colorScheme.error, modifier = Modifier.weight(1f).testTag("perfil.medico.soloAdultos"))
                TextButton(onClick = viewModel::quitarMedico, modifier = Modifier.testTag("perfil.medico.quitar")) { Text("Quitar Médico") }
            }
        }
        (estado as? EstadoDeCrearPerfil.Error)?.let { actual ->
            Text(TextosDePerfil.mensajeDe(actual.error), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("perfil.error"))
            OutlinedButton(
                onClick = viewModel::reintentar,
                modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("perfil.reintentar"),
            ) { Text("Reintentar") }
        }
        Button(
            onClick = viewModel::guardar,
            enabled = !guardando,
            modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("perfil.guardar"),
        ) { if (guardando) CircularProgressIndicator() else Text("Guardar perfil") }
    }
}

/** C-03 · P-2: al arrancar sin red y sin la marca de perfil confirmado. «Reintentar» vuelve a preguntar al servidor. */
@Composable
fun PerfilSinConexionScreen(reintentar: () -> Unit, cerrarSesion: () -> Unit, modifier: Modifier = Modifier) {
    BackHandler {} // CA-7
    Column(
        modifier = modifier.fillMaxSize().padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text("Crea tu perfil", style = MaterialTheme.typography.headlineMedium)
        Text(
            TextosDePerfil.SIN_CONEXION_AL_ARRANCAR,
            style = MaterialTheme.typography.titleMedium,
            textAlign = TextAlign.Center,
            modifier = Modifier.testTag("perfil.sinConexion"),
        )
        Button(
            onClick = reintentar,
            modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("perfil.sinConexion.reintentar"),
        ) { Text("Reintentar") }
        TextButton(onClick = cerrarSesion, modifier = Modifier.testTag("perfil.cerrarSesion")) { Text("Cerrar sesión") }
    }
}

/** Foto circular a partir de los bytes (JPEG, PNG o HEIC), o un círculo vacío. */
@Composable
internal fun FotoRedonda(bytes: ByteArray?, lado: Int) {
    val imagen = remember(bytes) { bytes?.let { runCatching { BitmapFactory.decodeByteArray(it, 0, it.size) }.getOrNull() } }
    Box(
        Modifier.size(lado.dp).clip(CircleShape).background(MaterialTheme.colorScheme.surfaceVariant),
        contentAlignment = Alignment.Center,
    ) {
        if (imagen != null) {
            Image(imagen.asImageBitmap(), contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.size(lado.dp))
        }
    }
}
