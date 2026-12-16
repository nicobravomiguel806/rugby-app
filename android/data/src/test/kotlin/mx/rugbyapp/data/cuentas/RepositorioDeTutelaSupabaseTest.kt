package mx.rugbyapp.data.cuentas

import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import java.io.IOException
import java.time.Clock
import java.time.Instant
import java.time.ZoneOffset
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonPrimitive
import mx.rugbyapp.data.cuentas.RespuestasDePrueba.cliente
import mx.rugbyapp.data.cuentas.RespuestasDePrueba.cuerpo
import mx.rugbyapp.data.cuentas.RespuestasDePrueba.json
import mx.rugbyapp.domain.cuentas.CodigoDeVinculo
import mx.rugbyapp.domain.cuentas.CredencialNativa
import mx.rugbyapp.domain.cuentas.ErrorDeTutela
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo.AUTORIZADO
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo.FALTA_AUTORIZACION
import mx.rugbyapp.domain.cuentas.EstadoDelVinculo.TERMINADO
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.ProveedorDeIdentidad
import mx.rugbyapp.domain.cuentas.ResultadoDeVincular
import mx.rugbyapp.domain.cuentas.RolEnVinculo.SOY_MENOR
import mx.rugbyapp.domain.cuentas.RolEnVinculo.SOY_TUTOR
import mx.rugbyapp.domain.cuentas.Vinculo
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

/**
 * C-05 · RepositorioDeTutelaSupabase y RelojCivilDelSistema sin red (ADR 0015): el HTTP lo responde un motor falso.
 * Mismos casos que ios/Packages/Data/Tests/DataTests/RepositorioDeTutelaSupabaseTests.swift.
 */
class RepositorioDeTutelaSupabaseTest {
    private val menor = "0c5d0000-0000-4000-8000-000000000102"

    private suspend fun repositorioConSesion(servidor: ServidorFalsoDePrueba): RepositorioDeTutelaSupabase {
        servidor.responder = { respond(RespuestasDePrueba.sesion, HttpStatusCode.OK, json) }
        val compartido = cliente(servidor)
        RepositorioDeSesionSupabase(compartido).iniciarSesion(CredencialNativa(ProveedorDeIdentidad.GOOGLE, "id", null), "n")
        return RepositorioDeTutelaSupabase(compartido)
    }

    private suspend fun esperarError(esperado: ErrorDeTutela, bloque: suspend () -> Unit) {
        try {
            bloque()
            fail("Se esperaba $esperado")
        } catch (e: ErrorDeTutela) {
            assertEquals(esperado, e)
        }
    }

    private fun codigo(texto: String = "ABC234") = CodigoDeVinculo.desde(texto)

    private val vinculosJSON = """
        [{"otra_persona":"0C5D0000-0000-4000-8000-000000000102","nombre":"Mateo","apellidos":"Ruiz","fecha_de_nacimiento":"2011-06-01","rol":"tutor","estado":"falta_autorizacion"},
         {"otra_persona":"0c5d0000-0000-4000-8000-000000000114","nombre":null,"apellidos":null,"fecha_de_nacimiento":null,"rol":"tutor","estado":"terminado"},
         {"otra_persona":"0c5d0000-0000-4000-8000-000000000101","nombre":"Laura","apellidos":"Pérez","fecha_de_nacimiento":null,"rol":"menor","estado":"autorizado"}]
    """.trimIndent()

    private fun ServidorFalsoDePrueba.rest() = pedidos.filter { it.first.url.encodedPath.startsWith("/rest/") }

    // Generar código (CP-224)

    @Test fun `CP-224b generarCodigo llama a la RPC sin parametros y lee el vencimiento del servidor`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("""[{"code":"K7M2QX","expires_at":"2026-12-16T18:30:00.123456+00:00"}]""", HttpStatusCode.OK, json) }

        val generado = repo.generarCodigo()

        assertEquals("K7M2QX", generado.codigo.valor)
        assertEquals(Instant.parse("2026-12-16T18:30:00.123456Z"), generado.vence)
        val (pedido, texto) = servidor.pedidos.last()
        assertEquals("POST", pedido.method.value)
        assertEquals("/rest/v1/rpc/generar_codigo_de_vinculo", pedido.url.encodedPath)
        assertEquals("Bearer at-123", pedido.headers[HttpHeaders.Authorization])
        assertTrue("el servidor usa auth.uid(): no se manda el usuario", cuerpo(texto).isEmpty())
    }

    @Test fun `CP-224b un vencimiento sin fraccion tambien se lee`() {
        assertEquals(Instant.parse("2026-12-16T18:30:00Z"), RepositorioDeTutelaSupabase.instante("2026-12-16T18:30:00+00:00"))
        assertNull(RepositorioDeTutelaSupabase.instante("mañana"))
    }

    // Vincular (CP-225, CP-226, CP-233)

    @Test fun `CP-225a vincular manda el codigo normalizado y devuelve el vinculo de mis vinculos`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { pedido ->
            if (pedido.url.encodedPath == "/rest/v1/rpc/vincular_con_codigo") {
                respond("""[{"resultado":"vinculados","otra_persona":"$menor"}]""", HttpStatusCode.OK, json)
            } else {
                respond(vinculosJSON, HttpStatusCode.OK, json)
            }
        }

        val resultado = repo.vincular(codigo())

        assertEquals(
            ResultadoDeVincular.Vinculados(Vinculo(menor, "Mateo", "Ruiz", SOY_TUTOR, FALTA_AUTORIZACION, FechaCivil(2011, 6, 1))),
            resultado,
        )
        val pedidos = servidor.rest()
        assertEquals(listOf("/rest/v1/rpc/vincular_con_codigo", "/rest/v1/rpc/mis_vinculos"), pedidos.map { it.first.url.encodedPath })
        assertEquals(mapOf("p_codigo" to "ABC234"), cuerpo(pedidos[0].second).mapValues { it.value.jsonPrimitive.content })
    }

    @Test fun `CP-233c yaVinculados es exito y si mis vinculos falla devuelve el vinculo sin nombre`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { pedido ->
            if (pedido.url.encodedPath == "/rest/v1/rpc/mis_vinculos") throw IOException("se cortó")
            respond("""[{"resultado":"ya_vinculados","otra_persona":"$menor"}]""", HttpStatusCode.OK, json)
        }

        val resultado = repo.vincular(codigo())

        assertTrue(resultado is ResultadoDeVincular.YaVinculados)
        assertEquals(menor, resultado.vinculo.otraPersonaId)
        assertEquals("", resultado.vinculo.nombre)
    }

    @Test fun `CP-225 los resultados del servidor se traducen a errores de tutela`() = runTest {
        val casos = listOf(
            "codigo_invalido" to ErrorDeTutela.CodigoInvalido, "demasiados_intentos" to ErrorDeTutela.DemasiadosIntentos,
            "tutor_sin_aviso" to ErrorDeTutela.TutorSinAviso, "limite_de_tutores" to ErrorDeTutela.LimiteDeTutores,
            "sin_fecha" to ErrorDeTutela.SinFechaDeNacimiento, "algo_nuevo" to ErrorDeTutela.Servidor,
        )
        for ((resultado, esperado) in casos) {
            val servidor = ServidorFalsoDePrueba()
            val repo = repositorioConSesion(servidor)
            servidor.responder = { respond("""[{"resultado":"$resultado","otra_persona":null}]""", HttpStatusCode.OK, json) }

            esperarError(esperado) { repo.vincular(codigo()) }
            assertEquals(resultado, 0, servidor.pedidos.count { it.first.url.encodedPath == "/rest/v1/rpc/mis_vinculos" })
        }
    }

    // Autorizar (CP-227) y mis vínculos (CP-017, CP-229)

    @Test fun `CP-227 autorizar manda menor y version y devuelve si era nueva`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("false", HttpStatusCode.OK, json) }

        val nueva = repo.autorizar(menor, "v0-borrador")

        assertFalse("false = ya estaba (idempotente)", nueva)
        val (pedido, texto) = servidor.pedidos.last()
        assertEquals("/rest/v1/rpc/autorizar_menor", pedido.url.encodedPath)
        assertEquals(mapOf("p_menor" to menor, "p_version" to "v0-borrador"), cuerpo(texto).mapValues { it.value.jsonPrimitive.content })
    }

    @Test fun `CP-227a un no tutor recibe NoEresTutor`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("""{"code":"42501","message":"no_eres_tutor","details":null,"hint":null}""", HttpStatusCode.Forbidden, json) }

        esperarError(ErrorDeTutela.NoEresTutor) { repo.autorizar(menor, "v0-borrador") }
        esperarError(ErrorDeTutela.NoEresTutor) { repo.aprobarFoto(menor, "$menor/a.jpg") }
    }

    @Test fun `CP-017 mis vinculos traduce rol estado y fecha`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond(vinculosJSON, HttpStatusCode.OK, json) }

        val lista = repo.misVinculos()

        assertEquals(
            listOf(
                Vinculo(menor, "Mateo", "Ruiz", SOY_TUTOR, FALTA_AUTORIZACION, FechaCivil(2011, 6, 1)),
                Vinculo("0c5d0000-0000-4000-8000-000000000114", "", "", SOY_TUTOR, TERMINADO),
                Vinculo("0c5d0000-0000-4000-8000-000000000101", "Laura", "Pérez", SOY_MENOR, AUTORIZADO),
            ),
            lista,
        )
        assertEquals("/rest/v1/rpc/mis_vinculos", servidor.pedidos.last().first.url.encodedPath)
    }

    // Corregir fecha (CP-231) y foto (CP-232)

    @Test fun `CP-231 corregirFecha manda la fecha civil y traduce MenorDe13`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("", HttpStatusCode.NoContent, json) }

        repo.corregirFecha(menor, FechaCivil(2010, 3, 9))

        val (pedido, texto) = servidor.pedidos.last()
        assertEquals("/rest/v1/rpc/corregir_fecha_de_nacimiento_del_menor", pedido.url.encodedPath)
        assertEquals(mapOf("p_menor" to menor, "p_fecha" to "2010-03-09"), cuerpo(texto).mapValues { it.value.jsonPrimitive.content })
        servidor.responder = { respond("""{"code":"22023","message":"menor_de_13","details":null,"hint":null}""", HttpStatusCode.BadRequest, json) }
        esperarError(ErrorDeTutela.MenorDe13) { repo.corregirFecha(menor, FechaCivil(2020, 1, 1)) }
    }

    @Test fun `CP-232g aprobarFoto manda el menor y la ruta que vio el tutor y traduce FotoCambio`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("", HttpStatusCode.NoContent, json) }

        repo.aprobarFoto(menor, "$menor/a.jpg")

        val (pedido, texto) = servidor.pedidos.last()
        assertEquals("/rest/v1/rpc/aprobar_foto_del_menor", pedido.url.encodedPath)
        assertEquals(mapOf("p_menor" to menor, "p_ruta" to "$menor/a.jpg"), cuerpo(texto).mapValues { it.value.jsonPrimitive.content })
        servidor.responder = { respond("""{"code":"22023","message":"foto_cambio","details":null,"hint":null}""", HttpStatusCode.BadRequest, json) }
        esperarError(ErrorDeTutela.FotoCambio) { repo.aprobarFoto(menor, "$menor/a.jpg") }
    }

    @Test fun `CP-232f rutaDeFotoDelMenor lee profiles con la RLS`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("""[{"photo_path":"$menor/a.jpg"}]""", HttpStatusCode.OK, json) }

        assertEquals("$menor/a.jpg", repo.rutaDeFotoDelMenor(menor))

        val (pedido, _) = servidor.pedidos.last()
        assertEquals("GET", pedido.method.value)
        assertEquals("/rest/v1/profiles", pedido.url.encodedPath)
        assertEquals("photo_path", pedido.url.parameters["select"])
        assertEquals("eq.$menor", pedido.url.parameters["id"])
        servidor.responder = { respond("""[{"photo_path":null}]""", HttpStatusCode.OK, json) }
        assertNull(repo.rutaDeFotoDelMenor(menor))
        servidor.responder = { respond("[]", HttpStatusCode.OK, json) }
        assertNull("si la RLS no deja ver el perfil, no hay foto", repo.rutaDeFotoDelMenor(menor))
    }

    // Sin red, error del servidor y sin sesión (CP-233)

    @Test fun `CP-233a sin red es SinConexion`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { throw IOException("sin red") }

        esperarError(ErrorDeTutela.SinConexion) { repo.generarCodigo() }
        esperarError(ErrorDeTutela.SinConexion) { repo.vincular(codigo()) }
        esperarError(ErrorDeTutela.SinConexion) { repo.autorizar(menor, "v0-borrador") }
        esperarError(ErrorDeTutela.SinConexion) { repo.misVinculos() }
    }

    @Test fun `CP-233b otro error del servidor es Servidor`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("""{"code":"22023","message":"version_desactualizada","details":null,"hint":null}""", HttpStatusCode.BadRequest, json) }

        esperarError(ErrorDeTutela.Servidor) { repo.autorizar(menor, "v-vieja") }
        esperarError(ErrorDeTutela.Servidor) { repo.generarCodigo() }
    }

    @Test fun `sin sesion no usa la red`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = RepositorioDeTutelaSupabase(cliente(servidor))

        esperarError(ErrorDeTutela.Servidor) { repo.generarCodigo() }
        esperarError(ErrorDeTutela.Servidor) { repo.misVinculos() }
        assertTrue(servidor.pedidos.isEmpty())
    }
}

/** C-05 · P-6: el «hoy» es la fecha civil de la Ciudad de México, no la del teléfono ni la UTC. */
class RelojCivilDelSistemaTest {
    @Test fun `CP-220b la vispera a las 2330 de la CDMX sigue siendo el dia anterior`() {
        // 2026-12-15 05:30 UTC = 2026-12-14 23:30 en la CDMX (UTC−6, sin horario de verano desde 2022).
        val reloj = RelojCivilDelSistema(Clock.fixed(Instant.parse("2026-12-15T05:30:00Z"), ZoneOffset.UTC))

        assertEquals(FechaCivil(2026, 12, 14), reloj.hoyEnMexico())
    }

    @Test fun `CP-220b a las 0600 UTC ya es el dia siguiente en la CDMX`() {
        val reloj = RelojCivilDelSistema(Clock.fixed(Instant.parse("2026-12-15T06:00:00Z"), ZoneOffset.UTC))

        assertEquals(FechaCivil(2026, 12, 15), reloj.hoyEnMexico())
    }
}
