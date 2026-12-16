package mx.rugbyapp.domain.cuentas

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * C-03 · CP-015, CP-171 (validación del perfil) y CP-172a-b (formato y tamaño de la foto). Reglas de domain-model.md §1.
 * Mismos casos que ios/Packages/Domain/Tests/DomainTests/ValidadorDePerfilTests.swift.
 */
class ValidadorDePerfilTest {
    private val validador = ValidadorDePerfil()
    private val fotoJpeg = FotoOriginal(BytesDePrueba.jpeg)

    private fun datos(
        nombre: String = "Daniela",
        apellidos: String = "Pérez López",
        tipos: Set<TipoDePerfil> = setOf(TipoDePerfil.FAN),
        foto: FotoOriginal? = null,
        fecha: FechaCivil? = fechaDeAdulto,
    ) = DatosDePerfil(nombre, apellidos, tipos, foto, fecha)

    /** C-05 · El validador necesita el «hoy» de la CDMX; los datos de C-03 llevan una fecha de adulto. */
    private fun validar(d: DatosDePerfil) = validador.validar(d, hoyDePrueba)

    @Test fun `CP-015 nombre vacio es error de validacion`() {
        assertEquals(listOf(ErrorDePerfil.NombreInvalido), validar(datos(nombre = "")))
    }

    @Test fun `CP-171a solo Fan sin foto es valido`() {
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(tipos = setOf(TipoDePerfil.FAN), foto = null)))
    }

    @Test fun `CP-171b sin tipos es SinTipos`() {
        assertEquals(listOf(ErrorDePerfil.SinTipos), validar(datos(tipos = emptySet())))
    }

    @Test fun `CP-171c la precarga trae Fan marcado por defecto`() {
        val precarga = PrecargarPerfilUseCase().ejecutar(Sesion("u-1", "a@b.mx"))
        assertEquals(setOf(TipoDePerfil.FAN), precarga.tipos)
    }

    @Test fun `CP-171d limites de nombre y apellidos por separado`() {
        val cincuenta = "a".repeat(50)
        val cincuentaYUno = "a".repeat(51)
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(nombre = "A", apellidos = "B")))
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(nombre = cincuenta, apellidos = cincuenta)))
        assertEquals(listOf(ErrorDePerfil.NombreInvalido), validar(datos(nombre = "")))
        assertEquals(listOf(ErrorDePerfil.ApellidosInvalidos), validar(datos(apellidos = "")))
        assertEquals(listOf(ErrorDePerfil.NombreInvalido), validar(datos(nombre = cincuentaYUno)))
        assertEquals(listOf(ErrorDePerfil.ApellidosInvalidos), validar(datos(apellidos = cincuentaYUno)))
    }

    @Test fun `CP-171e solo espacios cuenta como vacio`() {
        assertEquals(
            listOf(ErrorDePerfil.NombreInvalido, ErrorDePerfil.ApellidosInvalidos),
            validar(datos(nombre = "   ", apellidos = "\t \n")),
        )
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(nombre = " " + "a".repeat(50) + " ")))
    }

    @Test fun `CP-171f cualquier tipo distinto de Fan sin foto es FotoObligatoria`() {
        val noFan = TipoDePerfil.entries.filter { !it.esFan }
        for (tipo in noFan) {
            assertEquals("tipo $tipo", listOf(ErrorDePerfil.FotoObligatoria), validar(datos(tipos = setOf(tipo))))
            assertEquals("fan + $tipo", listOf(ErrorDePerfil.FotoObligatoria), validar(datos(tipos = setOf(TipoDePerfil.FAN, tipo))))
            assertEquals("$tipo con foto", emptyList<ErrorDePerfil>(), validar(datos(tipos = setOf(tipo), foto = fotoJpeg)))
        }
        assertEquals(6, noFan.size)
    }

    @Test fun `CP-171g varios errores a la vez en orden fijo`() {
        assertEquals(
            listOf(ErrorDePerfil.NombreInvalido, ErrorDePerfil.ApellidosInvalidos, ErrorDePerfil.SinTipos),
            validar(datos(nombre = " ", apellidos = "", tipos = emptySet())),
        )
        assertEquals(
            listOf(ErrorDePerfil.NombreInvalido, ErrorDePerfil.ApellidosInvalidos, ErrorDePerfil.FotoObligatoria),
            validar(datos(nombre = "", apellidos = "", tipos = setOf(TipoDePerfil.JUGADOR))),
        )
        val gifGrande = FotoOriginal(BytesDePrueba.gif + ByteArray(ValidadorDePerfil.TAMANO_MAXIMO_DE_FOTO))
        assertEquals(
            listOf(ErrorDePerfil.NombreInvalido, ErrorDePerfil.FotoDemasiadoGrande, ErrorDePerfil.FormatoNoAdmitido),
            validar(datos(nombre = "", tipos = setOf(TipoDePerfil.JUGADOR), foto = gifGrande)),
        )
    }

    @Test fun `CP-171h normalizar recorta espacios y conserva los tipos`() {
        val normalizados = validador.normalizar(
            datos(nombre = "  Daniela ", apellidos = "\tPérez López  ", tipos = setOf(TipoDePerfil.JUGADOR, TipoDePerfil.PADRE)),
        )
        assertEquals(
            DatosDePerfilNormalizados("Daniela", "Pérez López", setOf(TipoDePerfil.JUGADOR, TipoDePerfil.PADRE), fechaDeAdulto),
            normalizados,
        )
    }

    @Test fun `CP-171i se cuentan puntos de codigo igual que en Swift`() {
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(nombre = "Ñ".repeat(50))))
        assertEquals(listOf(ErrorDePerfil.NombreInvalido), validar(datos(nombre = "Ñ".repeat(51))))
        // «Ñ» descompuesta (N + tilde combinante) son 2 puntos de código.
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(nombre = "Ñ".repeat(25))))
        assertEquals(listOf(ErrorDePerfil.NombreInvalido), validar(datos(nombre = "Ñ".repeat(25) + "a")))
        // Un emoji fuera del plano básico es 1 punto de código (2 unidades UTF-16).
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(apellidos = "🏉".repeat(50))))
        assertEquals(listOf(ErrorDePerfil.ApellidosInvalidos), validar(datos(apellidos = "🏉".repeat(51))))
    }

    @Test fun `CP-172a JPEG PNG y HEIC se admiten y GIF y WebP no`() {
        assertEquals(FormatoDeFoto.JPEG, FormatoDeFoto.detectar(BytesDePrueba.jpeg))
        assertEquals(FormatoDeFoto.PNG, FormatoDeFoto.detectar(BytesDePrueba.png))
        assertEquals(FormatoDeFoto.HEIC, FormatoDeFoto.detectar(BytesDePrueba.heic))
        assertNull(FormatoDeFoto.detectar(BytesDePrueba.gif))
        assertNull(FormatoDeFoto.detectar(BytesDePrueba.webp))
        assertNull(FormatoDeFoto.detectar(ByteArray(0)))
        for (bytes in listOf(BytesDePrueba.jpeg, BytesDePrueba.png, BytesDePrueba.heic)) {
            assertEquals(emptyList<ErrorDePerfil>(), validar(datos(tipos = setOf(TipoDePerfil.JUGADOR), foto = FotoOriginal(bytes))))
        }
        for (bytes in listOf(BytesDePrueba.gif, BytesDePrueba.webp)) {
            assertEquals(
                listOf(ErrorDePerfil.FormatoNoAdmitido),
                validar(datos(tipos = setOf(TipoDePerfil.JUGADOR), foto = FotoOriginal(bytes))),
            )
        }
    }

    @Test fun `CP-172b cinco MB exactos se admiten y un byte mas no`() {
        assertEquals(5_242_880, ValidadorDePerfil.TAMANO_MAXIMO_DE_FOTO)
        val exacta = FotoOriginal(BytesDePrueba.jpeg(5_242_880))
        val grande = FotoOriginal(BytesDePrueba.jpeg(5_242_881))
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(tipos = setOf(TipoDePerfil.JUGADOR), foto = exacta)))
        assertEquals(listOf(ErrorDePerfil.FotoDemasiadoGrande), validar(datos(tipos = setOf(TipoDePerfil.JUGADOR), foto = grande)))
        // También si el único tipo es Fan: la foto es opcional, pero si se elige, cumple las reglas.
        assertEquals(listOf(ErrorDePerfil.FotoDemasiadoGrande), validar(datos(tipos = setOf(TipoDePerfil.FAN), foto = grande)))
    }

    @Test fun `CP-172 la descripcion de la foto no imprime los bytes`() {
        val foto = FotoOriginal(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0x42))
        assertEquals("FotoOriginal(formato: jpeg, bytes: 4)", foto.toString())
        assertEquals("FotoProcesada(bytes: 3)", FotoProcesada(byteArrayOf(1, 2, 3)).toString())
    }

    @Test fun `CP-171 los valores crudos de los tipos son los del servidor`() {
        assertEquals(
            listOf("fan", "jugador", "entrenador", "manager", "medico", "arbitro", "padre"),
            TipoDePerfil.ordenParaMostrar.map { it.valorCrudo },
        )
    }

    /** C-03 Fase 2 · La pantalla de datos muestra «Obligatoria» u «Opcional» con la misma regla que valida (CA-5). */
    @Test fun `CP-171f la foto es obligatoria solo con algun tipo distinto de Fan`() {
        assertEquals(false, ValidadorDePerfil.fotoEsObligatoria(setOf(TipoDePerfil.FAN)))
        assertEquals(false, ValidadorDePerfil.fotoEsObligatoria(emptySet()))
        TipoDePerfil.entries.filter { !it.esFan }.forEach {
            assertEquals(it.toString(), true, ValidadorDePerfil.fotoEsObligatoria(setOf(TipoDePerfil.FAN, it)))
        }
    }

    // ── C-05 · CP-221, CP-222a y CP-230 ──
    @Test fun `CP-222a sin fecha es FechaObligatoria al final`() {
        assertEquals(listOf(ErrorDePerfil.FechaObligatoria), validar(datos(fecha = null)))
        assertEquals(
            listOf(ErrorDePerfil.NombreInvalido, ErrorDePerfil.SinTipos, ErrorDePerfil.FechaObligatoria),
            validar(datos(nombre = "", tipos = emptySet(), fecha = null)),
        )
    }

    @Test fun `CP-221 menor de 13 en el perfil es MenorDe13`() {
        assertEquals(listOf(ErrorDePerfil.MenorDe13), validar(datos(fecha = FechaCivil(2016, 1, 1))))
    }

    @Test fun `CP-230 un menor no puede ser medico`() {
        val medico = setOf(TipoDePerfil.MEDICO)
        assertEquals(listOf(ErrorDePerfil.MedicoMenorDeEdad), validar(datos(tipos = medico, foto = fotoJpeg, fecha = fechaDeMenor)))
        assertEquals(
            listOf(ErrorDePerfil.FechaObligatoria, ErrorDePerfil.MedicoMenorDeEdad),
            validar(datos(tipos = medico, foto = fotoJpeg, fecha = null)),
        )
        assertEquals(emptyList<ErrorDePerfil>(), validar(datos(tipos = medico, foto = fotoJpeg, fecha = fechaDeAdulto)))
        assertEquals(
            emptyList<ErrorDePerfil>(),
            validar(datos(tipos = setOf(TipoDePerfil.JUGADOR, TipoDePerfil.PADRE), foto = fotoJpeg, fecha = fechaDeMenor)),
        )
    }

    @Test fun `CP-230 medico permitido solo con fecha de adulto`() {
        assertEquals(true, validador.medicoPermitido(FechaCivil(2008, 12, 14), hoyDePrueba))
        assertEquals(false, validador.medicoPermitido(FechaCivil(2008, 12, 15), hoyDePrueba))
        assertEquals(false, validador.medicoPermitido(null, hoyDePrueba))
    }

    @Test fun `CP-171b validarTipos solo mira los tipos`() {
        assertEquals(listOf(ErrorDePerfil.SinTipos), validador.validarTipos(emptySet()))
        assertEquals(emptyList<ErrorDePerfil>(), validador.validarTipos(setOf(TipoDePerfil.FAN)))
    }
}
