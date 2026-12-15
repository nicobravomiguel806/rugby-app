package mx.rugbyapp.data.cuentas

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.first
import mx.rugbyapp.domain.cuentas.MarcaDePerfilConfirmado

private val Context.marcaDePerfil: DataStore<Preferences> by preferencesDataStore(name = "marca_de_perfil")

/**
 * C-03 · P-2: la marca «este usuario ya tiene perfil» para entrar sin red. Solo guarda el `usuarioId` (ningún dato
 * personal) en un DataStore sin cifrar, como aprobó el PO. Se borra al cerrar sesión (CP-177e). Nunca falla hacia
 * afuera (el puerto no lanza). Espejo en iOS: Data/Cuentas/AlmacenDeMarcaDePerfil.swift.
 */
class AlmacenDeMarcaDePerfil(private val almacen: DataStore<Preferences>) : MarcaDePerfilConfirmado {
    constructor(contexto: Context) : this(contexto.applicationContext.marcaDePerfil)

    override suspend fun guardar(usuarioId: String) {
        seguro { almacen.edit { it[CLAVE] = usuarioId } }
    }

    override suspend fun existe(usuarioId: String): Boolean =
        seguro { almacen.data.first()[CLAVE] == usuarioId } ?: false

    override suspend fun borrar() {
        seguro { almacen.edit { it.remove(CLAVE) } }
    }

    private suspend fun <T> seguro(bloque: suspend () -> T): T? = try {
        bloque()
    } catch (e: CancellationException) {
        throw e
    } catch (_: Exception) {
        null
    }

    internal companion object {
        val CLAVE = stringPreferencesKey("perfil_confirmado")
    }
}
