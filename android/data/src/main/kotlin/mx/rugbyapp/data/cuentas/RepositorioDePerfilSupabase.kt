package mx.rugbyapp.data.cuentas

import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.exceptions.HttpRequestException
import io.github.jan.supabase.exceptions.RestException
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.storage.BucketApi
import io.github.jan.supabase.storage.storage
import io.ktor.http.ContentType
import java.io.IOException
import java.util.UUID
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.add
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import mx.rugbyapp.domain.cuentas.DatosDePerfilNormalizados
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.FotoProcesada
import mx.rugbyapp.domain.cuentas.LectorDeFotoDePerfil
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.PerfilGuardado
import mx.rugbyapp.domain.cuentas.RepositorioDePerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil

/**
 * C-03 · El perfil en el servidor (CA-1, CA-5, CA-8, CA-9; ADR 0012). Espejo en iOS: Data/Cuentas/RepositorioDePerfilSupabase.swift.
 *
 * - perfilPropio: `select` de `profiles` con sus `profile_types` del usuario de la sesión (RLS: `puede_ver_perfil`).
 * - subirFoto: primero borra las fotos huérfanas de su carpeta (criterio del PO por H-2/H-10: el cupo de `avatars_alta`
 *   es de 3 objetos y una foto huérfana nunca la usa el perfil, porque todavía no existe), y después sube el JPEG ya
 *   procesado a `avatars/<uid>/<uuid>.jpg` con `upsert = false` (cada intento, un nombre nuevo).
 * - crearPerfil: RPC `crear_perfil(p_nombre, p_apellidos, p_fecha_de_nacimiento, p_tipos, p_foto)`. Nunca envía el
 *   usuario ni la liga: el servidor usa `auth.uid()`. `creado = false` si el perfil ya existía (CA-9).
 *   C-05: la fecha de nacimiento va como «AAAA-MM-DD» (D-1); el servidor la valida otra vez (D-3, P-7).
 * - registrarFechaDeNacimiento (C-05): RPC `registrar_fecha_de_nacimiento(p_fecha)` para perfiles sin fecha. Misma
 *   fecha = sin cambio (idempotente); otra fecha ya guardada → `fecha_ya_registrada` (D-10).
 * - borrarFoto: `delete` en `avatars` (la política `avatars_baja` nunca deja borrar la foto del perfil).
 * - leer (LectorDeFotoDePerfil): descarga autenticada con la sesión, sin URL pública ni firmada (CA-6).
 * Errores: sin red → SinConexion; sin sesión → SinSesion (sin tocar la red); RLS al crear (`perfiles_alta` exige el
 * aviso vigente) → AvisoNoAceptado; lo demás (incluidos `sin_tipos`, `foto_obligatoria`, `foto_invalida`, que Domain
 * ya valida) → Desconocido; C-05: `fecha_ya_registrada` → FechaYaRegistrada. supabase-kt 3.0.2 no expone el `code` de PostgREST: se reconoce por el mensaje (ADR 0009).
 */
class RepositorioDePerfilSupabase internal constructor(
    private val cliente: ClienteSupabase,
    private val nuevoNombre: () -> String,
) : RepositorioDePerfil, LectorDeFotoDePerfil {

    constructor(cliente: ClienteSupabase) : this(cliente, { UUID.randomUUID().toString() })

    override suspend fun perfilPropio(): Perfil? {
        val (supabase, uid) = conSesion()
        return ejecutar {
            supabase.from("profiles")
                .select(Columns.raw("id,first_name,last_name,photo_path,birth_date,profile_types(type)")) {
                    filter { eq("id", uid) }
                    limit(1)
                }
                .decodeList<JsonObject>()
                .firstOrNull()
                ?.let { fila ->
                    val tipos = (fila["profile_types"] as? JsonArray).orEmpty()
                        .mapNotNull { it.jsonObject["type"]?.jsonPrimitive?.contentOrNull }
                    perfilDe(fila, tipos)
                }
        }
    }

    override suspend fun subirFoto(foto: FotoProcesada): String {
        val (supabase, uid) = conSesion()
        val avatars = supabase.storage.from(BUCKET)
        borrarFotosHuerfanas(avatars, uid)
        val ruta = "$uid/${nuevoNombre()}.jpg"
        ejecutar {
            avatars.upload(ruta, foto.bytesJpeg) {
                upsert = false
                contentType = ContentType.Image.JPEG
            }
        }
        return ruta
    }

    override suspend fun crearPerfil(datos: DatosDePerfilNormalizados, rutaDeFoto: String?): PerfilGuardado {
        val (supabase, _) = conSesion()
        // En el orden de los chips, para que el cuerpo sea estable.
        val tipos = TipoDePerfil.ordenParaMostrar.filter { it in datos.tipos }.map { it.valorCrudo }
        return ejecutar {
            val fila = supabase.postgrest.rpc("crear_perfil", buildJsonObject {
                put("p_nombre", datos.nombre)
                put("p_apellidos", datos.apellidos)
                // `null` explícito sin fecha: el servidor responde fecha_obligatoria.
                put("p_fecha_de_nacimiento", datos.fechaDeNacimiento?.let { JsonPrimitive(it.toString()) } ?: JsonNull)
                putJsonArray("p_tipos") { tipos.forEach { add(it) } }
                put("p_foto", rutaDeFoto?.let(::JsonPrimitive) ?: JsonNull) // `null` explícito: Fan sin foto
            }).decodeList<JsonObject>().firstOrNull() ?: throw ErrorDePerfil.Desconocido
            val crudos = (fila["tipos"] as? JsonArray).orEmpty().mapNotNull { it.jsonPrimitive.contentOrNull }
            PerfilGuardado(perfilDe(fila, crudos), creado = fila["creado"]?.jsonPrimitive?.booleanOrNull == true)
        }
    }

    override suspend fun registrarFechaDeNacimiento(fecha: FechaCivil) {
        val (supabase, _) = conSesion()
        ejecutar { supabase.postgrest.rpc("registrar_fecha_de_nacimiento", buildJsonObject { put("p_fecha", fecha.toString()) }) }
    }

    override suspend fun borrarFoto(ruta: String) {
        val (supabase, _) = conSesion()
        ejecutar { supabase.storage.from(BUCKET).delete(listOf(ruta)) }
    }

    override suspend fun leer(ruta: String): ByteArray {
        val (supabase, _) = conSesion()
        return ejecutar { supabase.storage.from(BUCKET).downloadAuthenticated(ruta) }
    }

    /**
     * Criterio del PO (H-2/H-10): antes de subir, borra las fotos de su carpeta. Se llama solo cuando todavía no hay
     * perfil (Domain ya consultó `perfilPropio`), así que ninguna la usa el perfil; aun así, `avatars_baja` nunca deja
     * borrar la del perfil. Si falla, la subida sigue: en el peor caso el cupo da error y se puede reintentar.
     */
    private suspend fun borrarFotosHuerfanas(avatars: BucketApi, uid: String) {
        try {
            val rutas = avatars.list(uid).map { it.name }.filter { it.endsWith(".jpg") }.map { "$uid/$it" }
            if (rutas.isNotEmpty()) avatars.delete(rutas)
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            // la subida sigue
        }
    }

    /** Sin sesión no se llama a la red: la RPC y las políticas exigen `auth.uid()`. */
    private suspend fun conSesion(): Pair<SupabaseClient, String> {
        val supabase = cliente.supabase ?: throw ErrorDePerfil.Desconocido
        ejecutar { supabase.auth.awaitInitialization() }
        val sesion = supabase.auth.currentSessionOrNull() ?: throw ErrorDePerfil.SinSesion
        val uid = sesion.user?.id ?: supabase.auth.currentUserOrNull()?.id ?: throw ErrorDePerfil.SinSesion
        return supabase to uid.lowercase()
    }

    private suspend fun <T> ejecutar(bloque: suspend () -> T): T = try {
        bloque()
    } catch (e: CancellationException) {
        throw e
    } catch (e: Exception) {
        throw traducir(e)
    }

    internal companion object {
        const val BUCKET = "avatars"

        fun perfilDe(fila: JsonObject, tipos: List<String>) = Perfil(
            usuarioId = fila["id"]?.jsonPrimitive?.contentOrNull?.lowercase() ?: throw ErrorDePerfil.Desconocido,
            nombre = fila["first_name"]?.jsonPrimitive?.contentOrNull.orEmpty(),
            apellidos = fila["last_name"]?.jsonPrimitive?.contentOrNull.orEmpty(),
            tipos = tipos.mapNotNull { crudo -> TipoDePerfil.entries.firstOrNull { it.valorCrudo == crudo } }.toSet(),
            rutaDeFoto = (fila["photo_path"] as? JsonPrimitive)?.contentOrNull,
            fechaDeNacimiento = (fila["birth_date"] as? JsonPrimitive)?.contentOrNull?.let(FechaCivil::desdeISO),
        )

        fun traducir(e: Throwable): ErrorDePerfil = when (e) {
            is ErrorDePerfil -> e
            // `perfiles_alta` exige el aviso vigente: sin él, RLS niega el alta del perfil.
            is RestException -> when {
                e.error.contains("row-level security") -> ErrorDePerfil.AvisoNoAceptado
                // C-05 · Otro dispositivo guardó otra fecha antes (D-10).
                e.error.startsWith("fecha_ya_registrada") -> ErrorDePerfil.FechaYaRegistrada
                else -> ErrorDePerfil.Desconocido
            }
            is HttpRequestException, is IOException -> ErrorDePerfil.SinConexion
            else -> ErrorDePerfil.Desconocido
        }
    }
}
