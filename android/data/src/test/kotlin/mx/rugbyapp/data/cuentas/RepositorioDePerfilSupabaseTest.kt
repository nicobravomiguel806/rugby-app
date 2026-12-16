package mx.rugbyapp.data.cuentas

import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import java.io.File
import java.io.IOException
import java.nio.file.Files
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonPrimitive
import mx.rugbyapp.data.cuentas.RespuestasDePrueba.cliente
import mx.rugbyapp.data.cuentas.RespuestasDePrueba.cuerpo
import mx.rugbyapp.data.cuentas.RespuestasDePrueba.json
import mx.rugbyapp.domain.cuentas.CredencialNativa
import mx.rugbyapp.domain.cuentas.DatosDePerfilNormalizados
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.FormatoDeFoto
import mx.rugbyapp.domain.cuentas.FotoProcesada
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.PerfilGuardado
import mx.rugbyapp.domain.cuentas.ProveedorDeIdentidad
import mx.rugbyapp.domain.cuentas.TipoDePerfil.FAN
import mx.rugbyapp.domain.cuentas.TipoDePerfil.JUGADOR
import mx.rugbyapp.domain.cuentas.TipoDePerfil.PADRE
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

/**
 * C-03 · RepositorioDePerfilSupabase sin red (ADR 0012): las respuestas las da un MockEngine.
 * Mismos casos que ios/Packages/Data/Tests/DataTests/RepositorioDePerfilSupabaseTests.swift.
 */
class RepositorioDePerfilSupabaseTest {
    private val uid = "8f2c0a4e-1b2d-4c3e-9f00-123456789abc"
    private val nombre = "0b5d9c1e-0000-4000-8000-000000000001"
    private val datos = DatosDePerfilNormalizados("Daniela", "Pérez López", setOf(PADRE, JUGADOR), FechaCivil(1990, 5, 10))

    private suspend fun repositorioConSesion(servidor: ServidorFalsoDePrueba): RepositorioDePerfilSupabase {
        servidor.responder = { respond(RespuestasDePrueba.sesion, HttpStatusCode.OK, json) }
        val compartido = cliente(servidor)
        RepositorioDeSesionSupabase(compartido).iniciarSesion(CredencialNativa(ProveedorDeIdentidad.GOOGLE, "id", null), "n")
        return RepositorioDePerfilSupabase(compartido) { nombre }
    }

    private suspend fun esperarError(esperado: ErrorDePerfil, bloque: suspend () -> Unit) {
        try {
            bloque()
            fail("Se esperaba $esperado")
        } catch (e: ErrorDePerfil) {
            assertEquals(esperado, e)
        }
    }

    private fun ServidorFalsoDePrueba.despuesDelInicio() = pedidos.filter { !it.first.url.encodedPath.startsWith("/auth/") }

    // perfilPropio

    @Test fun `CP-177c perfilPropio lee su fila con sus tipos y el token del usuario`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = {
            respond("""[{"id":"$uid","first_name":"Daniela","last_name":"Pérez","photo_path":"$uid/x.jpg","birth_date":"1990-05-10","profile_types":[{"type":"jugador"},{"type":"padre"}]}]""", HttpStatusCode.OK, json)
        }

        val perfil = repo.perfilPropio()

        assertEquals(Perfil(uid, "Daniela", "Pérez", setOf(JUGADOR, PADRE), "$uid/x.jpg", FechaCivil(1990, 5, 10)), perfil)
        val (pedido, _) = servidor.pedidos.last()
        assertEquals("GET", pedido.method.value)
        assertEquals("/rest/v1/profiles", pedido.url.encodedPath)
        assertEquals("eq.$uid", pedido.url.parameters["id"])
        assertEquals("id,first_name,last_name,photo_path,birth_date,profile_types(type)", pedido.url.parameters["select"])
        assertEquals("Bearer at-123", pedido.headers[HttpHeaders.Authorization])
    }

    @Test fun `CP-177b sin fila no hay perfil`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("[]", HttpStatusCode.OK, json) }

        assertNull(repo.perfilPropio())
    }

    // crearPerfil

    @Test fun `CP-014 CP-222b crearPerfil llama a la RPC con la fecha y sin usuario ni liga`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = {
            respond("""[{"id":"$uid","first_name":"Daniela","last_name":"Pérez López","photo_path":"$uid/f.jpg","birth_date":"1990-05-10","tipos":["jugador","padre"],"creado":true}]""", HttpStatusCode.OK, json)
        }

        val guardado = repo.crearPerfil(datos, "$uid/f.jpg")

        assertEquals(PerfilGuardado(Perfil(uid, "Daniela", "Pérez López", setOf(JUGADOR, PADRE), "$uid/f.jpg", FechaCivil(1990, 5, 10)), creado = true), guardado)
        val (pedido, texto) = servidor.pedidos.last()
        assertEquals("POST", pedido.method.value)
        assertEquals("/rest/v1/rpc/crear_perfil", pedido.url.encodedPath)
        assertEquals("Bearer at-123", pedido.headers[HttpHeaders.Authorization])
        val campos = cuerpo(texto)
        assertEquals("sin usuario ni liga", setOf("p_nombre", "p_apellidos", "p_fecha_de_nacimiento", "p_tipos", "p_foto"), campos.keys)
        assertEquals("fecha civil AAAA-MM-DD (C-05, D-1)", "1990-05-10", campos["p_fecha_de_nacimiento"]?.jsonPrimitive?.content)
        assertEquals(listOf("jugador", "padre"), campos["p_tipos"]?.jsonArray?.map { it.jsonPrimitive.content })
        assertEquals("$uid/f.jpg", campos["p_foto"]?.jsonPrimitive?.content)
    }

    @Test fun `CP-014 solo Fan sin foto manda foto nula`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = {
            respond("""[{"id":"$uid","first_name":"Ana","last_name":"Ruiz","photo_path":null,"tipos":["fan"],"creado":true}]""", HttpStatusCode.OK, json)
        }

        val guardado = repo.crearPerfil(DatosDePerfilNormalizados("Ana", "Ruiz", setOf(FAN)), null)

        assertNull(guardado.perfil.rutaDeFoto)
        assertEquals("p_foto va como null explícito", JsonNull, cuerpo(servidor.pedidos.last().second)["p_foto"])
    }

    @Test fun `CP-174b si el perfil ya existia la RPC devuelve creado false`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = {
            respond("""[{"id":"$uid","first_name":"Otro","last_name":"Dispositivo","photo_path":null,"tipos":["fan"],"creado":false}]""", HttpStatusCode.OK, json)
        }

        val guardado = repo.crearPerfil(datos, null)

        assertFalse(guardado.creado)
        assertEquals("Otro", guardado.perfil.nombre)
    }

    @Test fun `CP-175 sin aviso vigente RLS niega el alta y es AvisoNoAceptado`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = {
            respond("""{"code":"42501","message":"new row violates row-level security policy for table \"profiles\"","details":null,"hint":null}""", HttpStatusCode.Forbidden, json)
        }

        esperarError(ErrorDePerfil.AvisoNoAceptado) { repo.crearPerfil(datos, null) }
    }

    @Test fun `CP-173 errores de validacion del servidor son Desconocido`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("""{"code":"22023","message":"foto_invalida","details":null,"hint":null}""", HttpStatusCode.BadRequest, json) }

        esperarError(ErrorDePerfil.Desconocido) { repo.crearPerfil(datos, "x") }
    }

    // Fecha de nacimiento (C-05)

    @Test fun `CP-222d registrarFechaDeNacimiento llama a la RPC con la fecha civil`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("true", HttpStatusCode.OK, json) }

        repo.registrarFechaDeNacimiento(FechaCivil(2011, 6, 1))

        val (pedido, texto) = servidor.pedidos.last()
        assertEquals("POST", pedido.method.value)
        assertEquals("/rest/v1/rpc/registrar_fecha_de_nacimiento", pedido.url.encodedPath)
        assertEquals("sin el usuario: auth.uid()", mapOf("p_fecha" to "2011-06-01"), cuerpo(texto).mapValues { it.value.jsonPrimitive.content })
    }

    @Test fun `CP-222d otra fecha ya guardada es FechaYaRegistrada y sin red SinConexion`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("""{"code":"22023","message":"fecha_ya_registrada","details":null,"hint":null}""", HttpStatusCode.BadRequest, json) }

        esperarError(ErrorDePerfil.FechaYaRegistrada) { repo.registrarFechaDeNacimiento(FechaCivil(2011, 6, 1)) }
        servidor.responder = { throw IOException("sin red") }
        esperarError(ErrorDePerfil.SinConexion) { repo.registrarFechaDeNacimiento(FechaCivil(2011, 6, 1)) }
    }

    @Test fun `CP-222c un perfil sin fecha se lee con fecha nula`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = {
            respond("""[{"id":"$uid","first_name":"Ana","last_name":"Ruiz","photo_path":null,"birth_date":null,"profile_types":[{"type":"fan"}]}]""", HttpStatusCode.OK, json)
        }

        assertNull(repo.perfilPropio()?.fechaDeNacimiento)
    }

    // Fotos

    @Test fun `CP-173g antes de subir borra las fotos huerfanas de su carpeta y sube con nombre nuevo sin upsert`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { pedido ->
            when (pedido.method.value to pedido.url.encodedPath) {
                "POST" to "/storage/v1/object/list/avatars" ->
                    respond("""[{"name":"vieja-1.jpg","id":"3f0e0000-0000-4000-8000-000000000001","updated_at":"2026-11-18T00:00:00Z","created_at":"2026-11-18T00:00:00Z","last_accessed_at":"2026-11-18T00:00:00Z","metadata":{"size":1024,"mimetype":"image/jpeg"}},{"name":"vieja-2.jpg","id":"3f0e0000-0000-4000-8000-000000000002","updated_at":"2026-11-18T00:00:00Z","created_at":"2026-11-18T00:00:00Z","last_accessed_at":"2026-11-18T00:00:00Z","metadata":{"size":1024,"mimetype":"image/jpeg"}},{"name":".emptyFolderPlaceholder","id":"3f0e0000-0000-4000-8000-000000000003","updated_at":"2026-11-18T00:00:00Z","created_at":"2026-11-18T00:00:00Z","last_accessed_at":"2026-11-18T00:00:00Z","metadata":{"size":1024,"mimetype":"image/jpeg"}}]""", HttpStatusCode.OK, json)
                "DELETE" to "/storage/v1/object/avatars" -> respond("""[{"name":"vieja-1.jpg"},{"name":"vieja-2.jpg"}]""", HttpStatusCode.OK, json)
                else -> respond("""{"Key":"avatars/x","Id":"1"}""", HttpStatusCode.OK, json)
            }
        }

        val ruta = repo.subirFoto(FotoProcesada(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0xD9.toByte())))

        assertEquals("$uid/$nombre.jpg", ruta)
        val pedidos = servidor.despuesDelInicio()
        assertEquals(
            listOf("POST /storage/v1/object/list/avatars", "DELETE /storage/v1/object/avatars", "POST /storage/v1/object/avatars/$uid/$nombre.jpg"),
            pedidos.map { "${it.first.method.value} ${it.first.url.encodedPath}" },
        )
        assertEquals("solo lista su carpeta", uid, cuerpo(pedidos[0].second)["prefix"]?.jsonPrimitive?.content)
        assertEquals(listOf("$uid/vieja-1.jpg", "$uid/vieja-2.jpg"), cuerpo(pedidos[1].second)["prefixes"]?.jsonArray?.map { it.jsonPrimitive.content })
        val subida = pedidos[2].first
        assertEquals("false", subida.headers["x-upsert"])
        assertEquals("Bearer at-123", subida.headers[HttpHeaders.Authorization])
        assertEquals("anon-de-prueba", subida.headers["apikey"])
        assertEquals("se declara JPEG (el bucket solo acepta image/jpeg)", "image/jpeg", subida.body.contentType?.toString())
        assertEquals("sube los 4 bytes del JPEG procesado", 4L, subida.body.contentLength)
    }

    @Test fun `CP-173g sin huerfanas no borra nada y si listar falla sube igual`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { pedido ->
            if (pedido.url.encodedPath == "/storage/v1/object/list/avatars") respond("""{"message":"x"}""", HttpStatusCode.InternalServerError, json)
            else respond("""{"Key":"avatars/x","Id":"1"}""", HttpStatusCode.OK, json)
        }

        repo.subirFoto(FotoProcesada(byteArrayOf(0xFF.toByte(), 0xD8.toByte())))

        assertEquals("lista (falla) y sube; no borra", listOf("POST", "POST"), servidor.despuesDelInicio().map { it.first.method.value })
    }

    @Test fun `CP-173b borrarFoto borra solo esa ruta`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond("[]", HttpStatusCode.OK, json) }

        repo.borrarFoto("$uid/f.jpg")

        val (pedido, texto) = servidor.pedidos.last()
        assertEquals("DELETE", pedido.method.value)
        assertEquals(listOf("$uid/f.jpg"), cuerpo(texto)["prefixes"]?.jsonArray?.map { it.jsonPrimitive.content })
    }

    @Test fun `CP-178 la foto de Mi perfil se descarga con la sesion`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { respond(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()), HttpStatusCode.OK) }

        val bytes = repo.leer("$uid/f.jpg")

        assertArrayEquals(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()), bytes)
        val (pedido, _) = servidor.pedidos.last()
        assertEquals("GET", pedido.method.value)
        assertTrue("privado: nunca /object/public (${pedido.url.encodedPath})", pedido.url.encodedPath.endsWith("/avatars/$uid/f.jpg") &&
            !pedido.url.encodedPath.contains("/public/"))
        assertEquals("Bearer at-123", pedido.headers[HttpHeaders.Authorization])
    }

    // Sin red y sin sesión

    @Test fun `CP-173e sin red es SinConexion`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = repositorioConSesion(servidor)
        servidor.responder = { throw IOException("sin red") }

        esperarError(ErrorDePerfil.SinConexion) { repo.perfilPropio() }
        esperarError(ErrorDePerfil.SinConexion) { repo.crearPerfil(datos, null) }
        esperarError(ErrorDePerfil.SinConexion) { repo.subirFoto(FotoProcesada(byteArrayOf(1))) }
    }

    @Test fun `sin sesion no usa la red`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        val repo = RepositorioDePerfilSupabase(cliente(servidor))

        esperarError(ErrorDePerfil.SinSesion) { repo.perfilPropio() }
        esperarError(ErrorDePerfil.SinSesion) { repo.crearPerfil(datos, null) }
        esperarError(ErrorDePerfil.SinSesion) { repo.subirFoto(FotoProcesada(byteArrayOf(1))) }
        esperarError(ErrorDePerfil.SinSesion) { repo.leer("x/y.jpg") }
        assertTrue(servidor.pedidos.isEmpty())
    }
}

/** C-03 · La foto de la precarga solo se baja de Google por https (la URL sale de `user_metadata`, que escribe el cliente). */
class DescargadorDeFotoDeGoogleTest {
    @Test fun `CP-171c solo https de googleusercontent`() {
        assertEquals("pide 512 px en lugar de la miniatura", "https://lh3.googleusercontent.com/a/ACg8=s512-c",
            DescargadorDeFotoDeGoogle.urlPermitida("https://lh3.googleusercontent.com/a/ACg8=s96-c"))
        assertEquals("https://lh3.googleusercontent.com/a/ACg8", DescargadorDeFotoDeGoogle.urlPermitida("https://lh3.googleusercontent.com/a/ACg8"))
        assertNull(DescargadorDeFotoDeGoogle.urlPermitida("http://lh3.googleusercontent.com/a/x"))
        assertNull(DescargadorDeFotoDeGoogle.urlPermitida("https://googleusercontent.com.malo.mx/a/x"))
        assertNull(DescargadorDeFotoDeGoogle.urlPermitida("https://malogoogleusercontent.com/a/x"))
        assertNull(DescargadorDeFotoDeGoogle.urlPermitida("https://usuario@lh3.googleusercontent.com/a/x"))
        assertNull(DescargadorDeFotoDeGoogle.urlPermitida("file:///etc/passwd"))
    }

    @Test fun `CP-171c una URL no permitida no toca la red`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        try {
            DescargadorDeFotoDeGoogle(servidor.motor).descargar("https://ejemplo.mx/foto.jpg")
            fail("Se esperaba un error")
        } catch (e: ErrorDePerfil) {
            assertEquals(ErrorDePerfil.FotoNoProcesable, e)
        }
        assertTrue(servidor.pedidos.isEmpty())
    }

    @Test fun `CP-171c baja la foto como FotoOriginal y sin red es SinConexion`() = runTest {
        val servidor = ServidorFalsoDePrueba()
        servidor.responder = { respond(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0xE0.toByte()), HttpStatusCode.OK) }
        val descargador = DescargadorDeFotoDeGoogle(servidor.motor)

        val foto = descargador.descargar("https://lh3.googleusercontent.com/a/x")

        assertEquals(FormatoDeFoto.JPEG, foto.formato)
        assertNull("sin la sesión de Supabase", servidor.pedidos.last().first.headers[HttpHeaders.Authorization])
        servidor.responder = { throw IOException("sin red") }
        try {
            descargador.descargar("https://lh3.googleusercontent.com/a/x")
            fail("Se esperaba SinConexion")
        } catch (e: ErrorDePerfil) {
            assertEquals(ErrorDePerfil.SinConexion, e)
        }
    }
}

/** C-03 · P-2: la marca solo guarda el usuario y se borra al cerrar sesión (CP-177d-e). */
class AlmacenDeMarcaDePerfilTest {
    @Test fun `CP-177d guarda solo el usuario y se borra`() = runTest {
        val carpeta = Files.createTempDirectory("marca").toFile()
        val almacen = PreferenceDataStoreFactory.create(scope = backgroundScope) { File(carpeta, "marca.preferences_pb") }
        val marca = AlmacenDeMarcaDePerfil(almacen)

        assertFalse(marca.existe("u-1"))
        marca.guardar("u-1")
        assertTrue(marca.existe("u-1"))
        assertFalse("la marca es de ese usuario", marca.existe("u-2"))
        assertEquals("solo el id", mapOf("perfil_confirmado" to "u-1"), almacen.data.first().asMap().mapKeys { it.key.name })
        marca.borrar()
        assertFalse(marca.existe("u-1"))
        carpeta.deleteRecursively()
    }
}
