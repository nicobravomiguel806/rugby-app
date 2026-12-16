package mx.rugbyapp.presentation.cuentas

import java.time.Instant
import kotlinx.coroutines.CompletableDeferred
import mx.rugbyapp.domain.cuentas.CodigoDeVinculo
import mx.rugbyapp.domain.cuentas.CodigoGenerado
import mx.rugbyapp.domain.cuentas.DatosDePerfilNormalizados
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.RelojCivil
import mx.rugbyapp.domain.cuentas.RepositorioDeTutela
import mx.rugbyapp.domain.cuentas.ResultadoDeVincular
import mx.rugbyapp.domain.cuentas.RolEnVinculo
import mx.rugbyapp.domain.cuentas.Vinculo
import mx.rugbyapp.domain.cuentas.DescargadorDeFotoDePrecarga
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FotoOriginal
import mx.rugbyapp.domain.cuentas.FotoProcesada
import mx.rugbyapp.domain.cuentas.LectorDeFotoDePerfil
import mx.rugbyapp.domain.cuentas.MarcaDePerfilConfirmado
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.PerfilGuardado
import mx.rugbyapp.domain.cuentas.ProcesadorDeFoto
import mx.rugbyapp.domain.cuentas.RepositorioDePerfil

// C-03 · Fakes de los puertos del perfil para los ViewModels. Espejo en iOS: PresentationTests/FakesDePerfil.swift.

class PerfilFalso : RepositorioDePerfil, LectorDeFotoDePerfil {
    var existente: Perfil? = null
    var error: ErrorDePerfil? = null
    val creados = mutableListOf<DatosDePerfilNormalizados>()
    val fechasRegistradas = mutableListOf<FechaCivil>()

    override suspend fun perfilPropio(): Perfil? { error?.let { throw it }; return existente }
    override suspend fun subirFoto(foto: FotoProcesada): String { error?.let { throw it }; return "u-1/foto.jpg" }
    override suspend fun crearPerfil(datos: DatosDePerfilNormalizados, rutaDeFoto: String?): PerfilGuardado {
        error?.let { throw it }
        creados += datos
        val perfil = Perfil("u-1", datos.nombre, datos.apellidos, datos.tipos, rutaDeFoto, datos.fechaDeNacimiento)
        existente = perfil
        return PerfilGuardado(perfil, creado = true)
    }
    override suspend fun borrarFoto(ruta: String) {}
    override suspend fun registrarFechaDeNacimiento(fecha: FechaCivil) {
        error?.let { throw it }
        fechasRegistradas += fecha
    }
    override suspend fun leer(ruta: String): ByteArray { error?.let { throw it }; return byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()) }
}

class ProcesadorFalso : ProcesadorDeFoto {
    override fun procesar(foto: FotoOriginal) = FotoProcesada(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()))
}

class MarcaFalsa : MarcaDePerfilConfirmado {
    var usuarioId: String? = null
    override suspend fun guardar(usuarioId: String) { this.usuarioId = usuarioId }
    override suspend fun existe(usuarioId: String) = this.usuarioId == usuarioId
    override suspend fun borrar() { usuarioId = null }
}

class DescargadorFalso : DescargadorDeFotoDePrecarga {
    var foto: FotoOriginal? = null
    override suspend fun descargar(url: String): FotoOriginal = foto ?: throw ErrorDePerfil.SinConexion
}

object FotosDePrueba {
    val jpeg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0xE0.toByte(), 0x00, 0x10)
}

// C-05 · Fakes de la tutela. Espejo en iOS: PresentationTests/FakesDePerfil.swift.

/** «Hoy» fijo de las pruebas: 2026-12-14 en la CDMX. */
class RelojFijo(private val hoy: FechaCivil = FechaCivil(2026, 12, 14)) : RelojCivil {
    override fun hoyEnMexico() = hoy
}

/** Repositorio de tutela falso. `puerta` deja la llamada en vuelo para probar el doble toque (CP-234a). */
class TutelaFalsa : RepositorioDeTutela {
    var error: ErrorDeTutela? = null
    var vinculos: List<Vinculo> = emptyList()
    var codigo = CodigoGenerado(CodigoDeVinculo.desde("K7M2QX"), Instant.parse("2026-12-16T18:30:00Z"))
    var puerta: CompletableDeferred<Unit>? = null
    val llamadas = mutableListOf<String>()
    val codigosRecibidos = mutableListOf<String>()

    private suspend fun registrar(llamada: String) {
        llamadas += llamada
        puerta?.await()
        error?.let { throw it }
    }

    override suspend fun generarCodigo(): CodigoGenerado { registrar("generar"); return codigo }
    override suspend fun vincular(codigo: CodigoDeVinculo): ResultadoDeVincular {
        codigosRecibidos += codigo.valor
        registrar("vincular")
        return ResultadoDeVincular.Vinculados(MENOR)
    }
    override suspend fun autorizar(menorId: String, versionDelAviso: String): Boolean { registrar("autorizar"); return true }
    override suspend fun misVinculos(): List<Vinculo> { registrar("misVinculos"); return vinculos }
    override suspend fun corregirFecha(menorId: String, fecha: FechaCivil) = registrar("corregir")
    /** `profiles.photo_path` del menor en el "servidor" (H-1). Si el menor la cambia, aprobar otra da `FotoCambio`. */
    var rutaDeFoto: String? = "m-1/a.jpg"
    val rutasAprobadas = mutableListOf<String>()
    override suspend fun rutaDeFotoDelMenor(menorId: String): String? = rutaDeFoto
    override suspend fun aprobarFoto(menorId: String, ruta: String) {
        registrar("aprobarFoto")
        if (ruta != rutaDeFoto) throw ErrorDeTutela.FotoCambio
        rutasAprobadas += ruta
    }

    companion object {
        val MENOR = Vinculo("m-1", "Mateo", "Ruiz", RolEnVinculo.SOY_TUTOR, EstadoDelVinculo.FALTA_AUTORIZACION, FechaCivil(2011, 6, 1))
    }
}
