package mx.rugbyapp.domain.cuentas

import java.time.Instant

/**
 * C-05 · Fakes de la tutela: el reloj civil fijo y el repositorio que imita al servidor (ADR 0015).
 * Espejo en iOS: ios/Packages/Domain/Tests/DomainTests/FakesDeTutela.swift.
 */
class RelojCivilFijo(private val hoy: FechaCivil) : RelojCivil {
    override fun hoyEnMexico() = hoy
}

/** «Hoy» de las pruebas: 2026-12-14. */
val hoyDePrueba = FechaCivil(2026, 12, 14)
/** Un adulto (36 años) y un menor de 15 en [hoyDePrueba]. */
val fechaDeAdulto = FechaCivil(1990, 5, 10)
val fechaDeMenor = FechaCivil(2011, 6, 1)

class RepositorioDeTutelaFalso(val bitacora: Bitacora = Bitacora()) : RepositorioDeTutela {
    /** Códigos que el "servidor" conoce y con quién vinculan. */
    var codigos: Map<String, Vinculo> = emptyMap()
    /** Códigos ya canjeados por la cuenta de la sesión. */
    val canjeados = mutableSetOf<String>()
    var errorAlVincular: ErrorDeTutela? = null
    /** Respuesta perdida: el servidor vincula, pero la llamada lanza este error. */
    var errorTrasVincular: ErrorDeTutela? = null
    var codigoVigente: CodigoGenerado? = null
    var errorAlGenerar: ErrorDeTutela? = null
    var errorAlAutorizar: ErrorDeTutela? = null
    val consentimientos = mutableListOf<String>()
    val versionesRecibidas = mutableListOf<String>()
    var vinculos: List<Vinculo> = emptyList()
    var errorAlListar: ErrorDeTutela? = null
    var errorAlCorregir: ErrorDeTutela? = null
    val fechasCorregidas = mutableListOf<FechaCivil>()
    var errorAlAprobarFoto: ErrorDeTutela? = null
    val fotosAprobadas = mutableListOf<String>()
    /** `profiles.photo_path` de cada menor, como lo ve el tutor (H-1). */
    var rutasDeFoto: Map<String, String> = emptyMap()
    var errorAlLeerRuta: ErrorDeTutela? = null

    override suspend fun generarCodigo(): CodigoGenerado {
        bitacora.anotar("generarCodigo")
        errorAlGenerar?.let { throw it }
        return synchronized(this) {
            codigoVigente ?: CodigoGenerado(CodigoDeVinculo.desde("ABC234"), Instant.ofEpochSecond(1_800_000_000)).also { codigoVigente = it }
        }
    }

    override suspend fun vincular(codigo: CodigoDeVinculo): ResultadoDeVincular {
        bitacora.anotar("vincular(${codigo.valor})")
        errorAlVincular?.let { throw it }
        val vinculo = codigos[codigo.valor] ?: throw ErrorDeTutela.CodigoInvalido
        val resultado = synchronized(this) {
            if (codigo.valor in canjeados) ResultadoDeVincular.YaVinculados(vinculo)
            else ResultadoDeVincular.Vinculados(vinculo).also { canjeados += codigo.valor }
        }
        errorTrasVincular?.let { throw it }
        return resultado
    }

    override suspend fun autorizar(menorId: String, versionDelAviso: String): Boolean {
        bitacora.anotar("autorizar($menorId)")
        errorAlAutorizar?.let { throw it }
        return synchronized(this) {
            versionesRecibidas += versionDelAviso
            val llave = "$menorId/$versionDelAviso"
            if (llave in consentimientos) false else { consentimientos += llave; true }
        }
    }

    override suspend fun misVinculos(): List<Vinculo> {
        bitacora.anotar("misVinculos")
        errorAlListar?.let { throw it }
        return vinculos
    }

    override suspend fun corregirFecha(menorId: String, fecha: FechaCivil) {
        bitacora.anotar("corregirFecha($menorId,$fecha)")
        errorAlCorregir?.let { throw it }
        fechasCorregidas += fecha
    }

    override suspend fun rutaDeFotoDelMenor(menorId: String): String? {
        errorAlLeerRuta?.let { throw it }
        return rutasDeFoto[menorId]
    }

    /** Como el servidor (H-1): si se conoce la ruta actual y no es la que vio el tutor, `FotoCambio`. */
    override suspend fun aprobarFoto(menorId: String, ruta: String) {
        bitacora.anotar("aprobarFoto($menorId,$ruta)")
        errorAlAprobarFoto?.let { throw it }
        synchronized(this) {
            rutasDeFoto[menorId]?.let { if (it != ruta) throw ErrorDeTutela.FotoCambio }
            fotosAprobadas += menorId
        }
    }
}

/** Bytes de cada ruta; una ruta desconocida falla (sin red). */
class LectorDeFotoFalso(private val bytes: Map<String, ByteArray>) : LectorDeFotoDePerfil {
    override suspend fun leer(ruta: String): ByteArray = bytes[ruta] ?: throw ErrorDePerfil.Desconocido
}

/** El error que lanza un bloque `suspend`, o falla si no lanza. */
fun errorDe(bloque: suspend () -> Any?): Throwable =
    runCatching { correr(bloque) }.exceptionOrNull() ?: throw AssertionError("Se esperaba un error y no hubo")
