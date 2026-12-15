package mx.rugbyapp.presentation.cuentas

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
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
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.Vinculo

/**
 * C-05 · Pantallas de la tutela (§3.8): Mis vínculos, Código de vínculo, Vincular, Autoriza a <nombre> y Perfil del menor.
 * Espejo en iOS: Presentation/Cuentas/{MisVinculos,CodigoDeVinculo,Vincular,AutorizarMenor,PerfilDelMenor}View.swift.
 */
@Composable
fun MisVinculosScreen(
    viewModel: MisVinculosViewModel,
    tengoUnCodigo: () -> Unit,
    generarCodigo: () -> Unit,
    abrir: (Vinculo) -> Unit,
    modifier: Modifier = Modifier,
) {
    val estado by viewModel.estado.collectAsStateWithLifecycle()
    viewModel.estadoDelMenor.collectAsStateWithLifecycle().value
    LaunchedEffect(Unit) { viewModel.cargar() }
    Column(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(viewModel.titulo, style = MaterialTheme.typography.headlineMedium)
        viewModel.avisoDelMenor?.let { Text(it, modifier = Modifier.testTag("vinculos.avisoDelMenor")) }
        when (val actual = estado) {
            EstadoDeMisVinculos.Cargando -> CircularProgressIndicator()
            is EstadoDeMisVinculos.Error -> {
                Text(TextosDeTutela.mensajeDe(actual.error), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("vinculos.error"))
                OutlinedButton(onClick = viewModel::cargar, modifier = Modifier.defaultMinSize(minHeight = 48.dp)) { Text("Reintentar") }
            }
            is EstadoDeMisVinculos.Listo -> {
                if (actual.vinculos.isEmpty()) Text("Todavía no tienes vínculos")
                actual.vinculos.forEach { vinculo ->
                    if (viewModel.sePuedeAbrir(vinculo)) {
                        TextButton(onClick = { abrir(vinculo) }, modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("vinculos.fila")) {
                            Text(viewModel.descripcionDe(vinculo))
                        }
                    } else {
                        Text(viewModel.descripcionDe(vinculo), modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("vinculos.fila"))
                    }
                }
            }
        }
        Button(onClick = tengoUnCodigo, modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("vinculos.tengoCodigo")) {
            Text("Tengo un código")
        }
        OutlinedButton(onClick = generarCodigo, modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("vinculos.generar")) {
            Text("Generar código")
        }
    }
}

@Composable
fun CodigoDeVinculoScreen(viewModel: CodigoDeVinculoViewModel, modifier: Modifier = Modifier) {
    val estado by viewModel.estado.collectAsStateWithLifecycle()
    LaunchedEffect(Unit) { viewModel.cargar() }
    Column(modifier = modifier.fillMaxSize().padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text("Código de vínculo", style = MaterialTheme.typography.headlineMedium)
        when (val actual = estado) {
            EstadoDeCodigoDeVinculo.Cargando -> CircularProgressIndicator()
            is EstadoDeCodigoDeVinculo.Listo -> {
                Text(viewModel.codigo.orEmpty(), fontSize = 40.sp, fontFamily = FontFamily.Monospace, modifier = Modifier.testTag("codigo.valor"))
                Text(viewModel.vence.orEmpty(), modifier = Modifier.testTag("codigo.vence"))
                Text(viewModel.aviso, style = MaterialTheme.typography.bodySmall)
            }
            is EstadoDeCodigoDeVinculo.Error -> {
                Text(TextosDeTutela.mensajeDe(actual.error), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("codigo.error"))
                OutlinedButton(onClick = viewModel::cargar, modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp)) { Text("Reintentar") }
            }
        }
    }
}

@Composable
fun VincularScreen(viewModel: VincularViewModel, modifier: Modifier = Modifier) {
    val codigo by viewModel.codigo.collectAsStateWithLifecycle()
    val estado by viewModel.estado.collectAsStateWithLifecycle()
    val vinculando = estado == EstadoDeVincular.Vinculando
    Column(modifier = modifier.fillMaxSize().padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text("Vincular", style = MaterialTheme.typography.headlineMedium)
        OutlinedTextField(
            value = codigo,
            onValueChange = viewModel::cambiarCodigo,
            label = { Text("Código de 6 caracteres") },
            singleLine = true,
            keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, autoCorrectEnabled = false),
            modifier = Modifier.fillMaxWidth().testTag("vincular.codigo"),
        )
        (estado as? EstadoDeVincular.Error)?.let {
            Text(TextosDeTutela.mensajeDe(it.error), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("vincular.error"))
        }
        Button(
            onClick = viewModel::enviar,
            enabled = !vinculando,
            modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("vincular.enviar"),
        ) { if (vinculando) CircularProgressIndicator() else Text(if (estado is EstadoDeVincular.Error) "Reintentar" else "Vincular") }
    }
}

@Composable
fun AutorizarMenorScreen(viewModel: AutorizarMenorViewModel, urlDelAviso: String?, modifier: Modifier = Modifier) {
    val estado by viewModel.estado.collectAsStateWithLifecycle()
    var leido by remember { mutableStateOf(false) }
    val autorizando = estado == EstadoDeAutorizarMenor.Autorizando
    Column(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Text(viewModel.titulo, style = MaterialTheme.typography.headlineMedium)
        Text(
            "Como su mamá, papá o tutor, aceptas el Aviso de Privacidad en nombre de ${viewModel.menor.nombre}. " +
                "Así podrá unirse a un equipo y registrar sus datos.",
        )
        CasillaDelAviso(leido, { leido = it }, urlDelAviso)
        (estado as? EstadoDeAutorizarMenor.Error)?.let {
            Text(TextosDeTutela.mensajeDe(it.error), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("autorizar.error"))
        }
        Button(
            onClick = viewModel::aceptar,
            enabled = leido && !autorizando,
            modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).testTag("autorizar.aceptar"),
        ) { if (autorizando) CircularProgressIndicator() else Text(viewModel.boton) }
    }
}

@Composable
fun PerfilDelMenorScreen(viewModel: PerfilDelMenorViewModel, modifier: Modifier = Modifier) {
    val menor by viewModel.menor.collectAsStateWithLifecycle()
    val accion by viewModel.accion.collectAsStateWithLifecycle()
    val foto by viewModel.foto.collectAsStateWithLifecycle()
    LaunchedEffect(Unit) { viewModel.cargarFoto() }
    var corrigiendo by remember { mutableStateOf(false) }
    var fechaNueva by remember { mutableStateOf<FechaCivil?>(null) }
    var confirmar by remember { mutableStateOf(false) }
    fun guardar(fecha: FechaCivil) {
        corrigiendo = false
        viewModel.corregir(fecha)
    }
    Column(
        modifier = modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text("Perfil del menor", style = MaterialTheme.typography.headlineMedium)
        Text(viewModel.nombreCompleto, style = MaterialTheme.typography.headlineSmall, modifier = Modifier.testTag("menor.nombre"))
        viewModel.edad?.let { Text(it, modifier = Modifier.testTag("menor.edad")) }
        Text(viewModel.estado, modifier = Modifier.testTag("menor.estado"))
        when (val actual = accion) {
            AccionDelPerfilDelMenor.FotoAprobada -> Text("Foto aprobada", modifier = Modifier.testTag("menor.mensaje"))
            AccionDelPerfilDelMenor.FechaCorregida -> Text("Fecha corregida", modifier = Modifier.testTag("menor.mensaje"))
            AccionDelPerfilDelMenor.TutelaTerminada ->
                Text("${menor.nombre} ya es mayor de edad y administra su cuenta", modifier = Modifier.testTag("menor.mensaje"))
            is AccionDelPerfilDelMenor.Error ->
                Text(TextosDeTutela.mensajeDe(actual.error), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("menor.mensaje"))
            is AccionDelPerfilDelMenor.ErrorDeFecha ->
                Text(TextosDePerfil.mensajeDe(actual.error), color = MaterialTheme.colorScheme.error, modifier = Modifier.testTag("menor.mensaje"))
            AccionDelPerfilDelMenor.Ninguna, AccionDelPerfilDelMenor.EnCurso -> Unit
        }
        if (menor.estado != EstadoDelVinculo.TERMINADO) {
            // H-1: el tutor ve la foto que aprueba.
            if (foto != null) {
                Box(Modifier.testTag("menor.foto")) { FotoRedonda(foto?.bytes, 120) }
            } else {
                Text("Sin foto para aprobar", style = MaterialTheme.typography.bodySmall, modifier = Modifier.testTag("menor.sinFoto"))
            }
            OutlinedButton(
                onClick = viewModel::aprobarLaFoto,
                enabled = foto != null,
                modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("menor.aprobarFoto"),
            ) {
                Text("Aprobar foto")
            }
            OutlinedButton(onClick = { corrigiendo = true }, modifier = Modifier.defaultMinSize(minHeight = 48.dp).testTag("menor.corregirFecha")) {
                Text("Corregir fecha de nacimiento")
            }
            if (corrigiendo) {
                CampoDeFechaDeNacimiento(fechaNueva, viewModel.fechaPropuesta, null) { a, m, d -> fechaNueva = FechaCivil(a, m, d) }
                Button(
                    onClick = { fechaNueva?.let { if (viewModel.terminaLaTutela(it)) confirmar = true else guardar(it) } },
                    enabled = fechaNueva != null,
                    modifier = Modifier.defaultMinSize(minHeight = 48.dp),
                ) { Text("Guardar fecha") }
            }
        }
    }
    if (confirmar) {
        AlertDialog(
            onDismissRequest = { confirmar = false },
            text = { Text("Con esta fecha ya es mayor de edad y dejarás de ser su tutor") },
            confirmButton = { TextButton(onClick = { confirmar = false; fechaNueva?.let(::guardar) }) { Text("Guardar fecha") } },
            dismissButton = { TextButton(onClick = { confirmar = false }) { Text("Cancelar") } },
        )
    }
}
