package mx.rugbyapp.presentation.cuentas

import mx.rugbyapp.domain.cuentas.DatosDePerfilNormalizados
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

    override suspend fun perfilPropio(): Perfil? { error?.let { throw it }; return existente }
    override suspend fun subirFoto(foto: FotoProcesada): String { error?.let { throw it }; return "u-1/foto.jpg" }
    override suspend fun crearPerfil(datos: DatosDePerfilNormalizados, rutaDeFoto: String?): PerfilGuardado {
        error?.let { throw it }
        creados += datos
        val perfil = Perfil("u-1", datos.nombre, datos.apellidos, datos.tipos, rutaDeFoto)
        existente = perfil
        return PerfilGuardado(perfil, creado = true)
    }
    override suspend fun borrarFoto(ruta: String) {}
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
