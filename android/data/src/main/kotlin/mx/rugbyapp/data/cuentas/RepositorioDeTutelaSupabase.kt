package mx.rugbyapp.data.cuentas

import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.exceptions.HttpRequestException
import io.github.jan.supabase.exceptions.RestException
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import java.io.IOException
import java.time.OffsetDateTime
import java.time.format.DateTimeParseException
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.put
import mx.rugbyapp.domain.cuentas.CodigoDeVinculo
import mx.rugbyapp.domain.cuentas.CodigoGenerado
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.RepositorioDeTutela
import mx.rugbyapp.domain.cuentas.ResultadoDeVincular
import mx.rugbyapp.domain.cuentas.RolEnVinculo
import mx.rugbyapp.domain.cuentas.Vinculo

/**
 * C-05 · La tutela en el servidor (ADR 0015). Espejo en iOS: Data/Cuentas/RepositorioDeTutelaSupabase.swift.
 *
 * - generarCodigo: RPC `generar_codigo_de_vinculo()` → (code, expires_at). El servidor decide el código y su vencimiento.
 * - vincular: RPC `vincular_con_codigo(p_codigo)` → (resultado, otra_persona). Los resultados de negocio llegan como
 *   valor, no como error (así el servidor guarda el intento fallido, P-11). Para devolver el vínculo con su nombre y
 *   estado se lee `mis_vinculos()` justo después.
 * - autorizar: RPC `autorizar_menor(p_menor, p_version)` → `false` si ya estaba (idempotente, D-11).
 * - misVinculos: RPC `mis_vinculos()`; nada se guarda en el dispositivo (D-12).
 * - corregirFecha: RPC `corregir_fecha_de_nacimiento_del_menor(p_menor, p_fecha)` (D-10).
 * - rutaDeFotoDelMenor: `profiles.photo_path` del menor con la RLS de siempre (el tutor vigente lo ve; H-1).
 * - aprobarFoto: RPC `aprobar_foto_del_menor(p_menor, p_ruta)` con la ruta que vio el tutor (D-6, P-4, H-1).
 * Nunca envía el usuario de la sesión: el servidor usa `auth.uid()`. Errores: sin red → SinConexion (no llegó al
 * servidor, no gasta intentos); supabase-kt 3.0.2 no expone el `code`: los mensajes se traducen por su prefijo
 * (ADR 0009); lo demás → Servidor.
 */
class RepositorioDeTutelaSupabase(private val cliente: ClienteSupabase) : RepositorioDeTutela {

    override suspend fun generarCodigo(): CodigoGenerado {
        val supabase = conSesion()
        return ejecutar {
            val fila = supabase.postgrest.rpc("generar_codigo_de_vinculo").decodeList<JsonObject>().firstOrNull()
                ?: throw ErrorDeTutela.Servidor
            val vence = texto(fila, "expires_at")?.let(::instante) ?: throw ErrorDeTutela.Servidor
            val codigo = try {
                CodigoDeVinculo.desde(texto(fila, "code").orEmpty())
            } catch (_: ErrorDeTutela) {
                throw ErrorDeTutela.Servidor
            }
            CodigoGenerado(codigo, vence)
        }
    }

    override suspend fun vincular(codigo: CodigoDeVinculo): ResultadoDeVincular {
        val supabase = conSesion()
        val fila = ejecutar {
            supabase.postgrest.rpc("vincular_con_codigo", buildJsonObject { put("p_codigo", codigo.valor) })
                .decodeList<JsonObject>().firstOrNull() ?: throw ErrorDeTutela.Servidor
        }
        val yaEstaban = when (texto(fila, "resultado")) {
            "vinculados" -> false
            "ya_vinculados" -> true
            "codigo_invalido" -> throw ErrorDeTutela.CodigoInvalido
            "demasiados_intentos" -> throw ErrorDeTutela.DemasiadosIntentos
            "tutor_sin_aviso" -> throw ErrorDeTutela.TutorSinAviso
            "limite_de_tutores" -> throw ErrorDeTutela.LimiteDeTutores
            "sin_fecha" -> throw ErrorDeTutela.SinFechaDeNacimiento
            else -> throw ErrorDeTutela.Servidor
        }
        val otra = texto(fila, "otra_persona")?.lowercase() ?: throw ErrorDeTutela.Servidor
        // El vínculo ya quedó en el servidor: si la lectura falla, se devuelve sin nombre (Mis vínculos lo completa).
        val vinculo = try {
            misVinculos().firstOrNull { it.otraPersonaId == otra }
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            null
        } ?: Vinculo(otra, "", "", RolEnVinculo.SOY_TUTOR, EstadoDelVinculo.FALTA_AUTORIZACION)
        return if (yaEstaban) ResultadoDeVincular.YaVinculados(vinculo) else ResultadoDeVincular.Vinculados(vinculo)
    }

    override suspend fun autorizar(menorId: String, versionDelAviso: String): Boolean {
        val supabase = conSesion()
        return ejecutar {
            supabase.postgrest.rpc("autorizar_menor", buildJsonObject {
                put("p_menor", menorId)
                put("p_version", versionDelAviso)
            }).decodeAs<Boolean>()
        }
    }

    override suspend fun misVinculos(): List<Vinculo> {
        val supabase = conSesion()
        return ejecutar { supabase.postgrest.rpc("mis_vinculos").decodeList<JsonObject>().mapNotNull(::vinculo) }
    }

    override suspend fun corregirFecha(menorId: String, fecha: FechaCivil) {
        val supabase = conSesion()
        ejecutar {
            supabase.postgrest.rpc("corregir_fecha_de_nacimiento_del_menor", buildJsonObject {
                put("p_menor", menorId)
                put("p_fecha", fecha.toString())
            })
        }
    }

    override suspend fun rutaDeFotoDelMenor(menorId: String): String? {
        val supabase = conSesion()
        return ejecutar {
            supabase.from("profiles")
                .select(Columns.raw("photo_path")) {
                    filter { eq("id", menorId) }
                    limit(1)
                }
                .decodeList<JsonObject>()
                .firstOrNull()
                ?.let { texto(it, "photo_path") }
        }
    }

    override suspend fun aprobarFoto(menorId: String, ruta: String) {
        val supabase = conSesion()
        ejecutar {
            supabase.postgrest.rpc("aprobar_foto_del_menor", buildJsonObject {
                put("p_menor", menorId)
                put("p_ruta", ruta)
            })
        }
    }

    /** Sin sesión no se llama a la red: todas las RPC exigen `auth.uid()`. */
    private suspend fun conSesion(): SupabaseClient {
        val supabase = cliente.supabase ?: throw ErrorDeTutela.Servidor
        ejecutar { supabase.auth.awaitInitialization() }
        supabase.auth.currentSessionOrNull() ?: throw ErrorDeTutela.Servidor
        return supabase
    }

    private suspend fun <T> ejecutar(bloque: suspend () -> T): T = try {
        bloque()
    } catch (e: CancellationException) {
        throw e
    } catch (e: Exception) {
        throw traducir(e)
    }

    internal companion object {
        private fun texto(fila: JsonObject, clave: String) = (fila[clave] as? JsonPrimitive)?.contentOrNull

        fun vinculo(fila: JsonObject): Vinculo? {
            val rol = when (texto(fila, "rol")) {
                "tutor" -> RolEnVinculo.SOY_TUTOR
                "menor" -> RolEnVinculo.SOY_MENOR
                else -> return null
            }
            val estado = when (texto(fila, "estado")) {
                "autorizado" -> EstadoDelVinculo.AUTORIZADO
                "falta_autorizacion" -> EstadoDelVinculo.FALTA_AUTORIZACION
                "terminado" -> EstadoDelVinculo.TERMINADO
                else -> return null
            }
            return Vinculo(
                otraPersonaId = texto(fila, "otra_persona")?.lowercase() ?: return null,
                nombre = texto(fila, "nombre").orEmpty(),
                apellidos = texto(fila, "apellidos").orEmpty(),
                rol = rol,
                estado = estado,
                fechaDeNacimiento = texto(fila, "fecha_de_nacimiento")?.let(FechaCivil::desdeISO),
            )
        }

        /** `timestamptz` de PostgREST («2026-12-16T18:30:00.123456+00:00»), con o sin fracción de segundo. */
        fun instante(texto: String) = try {
            OffsetDateTime.parse(texto).toInstant()
        } catch (_: DateTimeParseException) {
            null
        }

        fun traducir(e: Throwable): ErrorDeTutela = when (e) {
            is ErrorDeTutela -> e
            is RestException -> when {
                e.error.startsWith("no_eres_tutor") -> ErrorDeTutela.NoEresTutor
                e.error.startsWith("menor_de_13") -> ErrorDeTutela.MenorDe13
                e.error.startsWith("sin_fecha") -> ErrorDeTutela.SinFechaDeNacimiento
                e.error.startsWith("foto_cambio") -> ErrorDeTutela.FotoCambio
                else -> ErrorDeTutela.Servidor
            }
            is HttpRequestException, is IOException -> ErrorDeTutela.SinConexion
            else -> ErrorDeTutela.Servidor
        }
    }
}
