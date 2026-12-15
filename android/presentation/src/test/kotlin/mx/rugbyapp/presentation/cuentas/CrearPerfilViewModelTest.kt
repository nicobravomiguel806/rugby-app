package mx.rugbyapp.presentation.cuentas

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import mx.rugbyapp.domain.cuentas.CrearPerfilUseCase
import mx.rugbyapp.domain.cuentas.DatosDePerfilPrecargados
import mx.rugbyapp.domain.cuentas.DescargarFotoDePrecargaUseCase
import mx.rugbyapp.domain.cuentas.ErrorDePerfil
import mx.rugbyapp.domain.cuentas.FechaCivil
import mx.rugbyapp.domain.cuentas.ObtenerEstadoDelMenorUseCase
import mx.rugbyapp.domain.cuentas.FotoOriginal
import mx.rugbyapp.domain.cuentas.LeerFotoDePerfilUseCase
import mx.rugbyapp.domain.cuentas.Perfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil
import mx.rugbyapp.domain.cuentas.TipoDePerfil.ARBITRO
import mx.rugbyapp.domain.cuentas.TipoDePerfil.FAN
import mx.rugbyapp.domain.cuentas.TipoDePerfil.JUGADOR
import mx.rugbyapp.domain.cuentas.TipoDePerfil.MEDICO
import mx.rugbyapp.domain.cuentas.TipoDePerfil.PADRE
import mx.rugbyapp.domain.cuentas.ValidadorDePerfil
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * C-03 · «Crea tu perfil» y «Mi perfil» (CA-4, CA-5, CA-8, CA-9). Espejo de
 * ios/Packages/Presentation/Tests/PresentationTests/CrearPerfilViewModelTests.swift.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class CrearPerfilViewModelTest {
    @Before fun setUp() { Dispatchers.setMain(UnconfinedTestDispatcher()) }
    @After fun tearDown() { Dispatchers.resetMain() }

    private fun vm(
        perfil: PerfilFalso = PerfilFalso(),
        descargador: DescargadorFalso = DescargadorFalso(),
        precarga: DatosDePerfilPrecargados = DatosDePerfilPrecargados("Daniela", "Pérez", setOf(FAN), null),
        tipos: Set<TipoDePerfil> = setOf(JUGADOR, PADRE),
    ) = CrearPerfilViewModel(
        CrearPerfilUseCase(ValidadorDePerfil(), ProcesadorFalso(), perfil, MarcaFalsa(), RelojFijo()),
        DescargarFotoDePrecargaUseCase(descargador),
        precarga,
        RelojFijo(),
    ).apply {
        cambiarTipos(tipos)
        elegirFecha(1990, 5, 10) // C-05 · adulto
    }

    @Test fun `CP-171c la precarga llena nombre apellidos y la foto de Google`() {
        val descargador = DescargadorFalso().apply { foto = FotoOriginal(FotosDePrueba.jpeg) }
        val modelo = vm(descargador = descargador, precarga = DatosDePerfilPrecargados("Daniela", "Pérez López", setOf(FAN), "https://lh3.googleusercontent.com/a/x"))

        modelo.cargarFotoDePrecarga()

        assertEquals("Daniela", modelo.nombre.value)
        assertEquals("Pérez López", modelo.apellidos.value)
        assertEquals(FotoOriginal(FotosDePrueba.jpeg), modelo.foto.value)
    }

    @Test fun `CP-171c sin red la foto de la precarga queda vacia`() {
        val modelo = vm(precarga = DatosDePerfilPrecargados("", "", setOf(FAN), "https://lh3.googleusercontent.com/a/x"))

        modelo.cargarFotoDePrecarga()

        assertNull(modelo.foto.value)
    }

    @Test fun `CP-171f la foto es obligatoria segun los tipos`() {
        val modelo = vm(tipos = setOf(FAN))
        assertFalse(modelo.fotoEsObligatoria)
        modelo.cambiarTipos(setOf(FAN, ARBITRO))
        assertTrue(modelo.fotoEsObligatoria)
    }

    @Test fun `CP-015 nombre vacio queda en el formulario sin usar la red`() {
        val perfil = PerfilFalso()
        val modelo = vm(perfil, tipos = setOf(FAN))
        modelo.cambiarNombre("  ")

        modelo.guardar()

        assertEquals(EstadoDeCrearPerfil.Editando(listOf(ErrorDePerfil.NombreInvalido)), modelo.estado.value)
        assertEquals(emptyList<Any>(), perfil.creados)
    }

    @Test fun `CP-014 guardar crea el perfil con Jugador y Padre`() {
        val modelo = vm()
        modelo.elegirFoto(FotosDePrueba.jpeg)

        modelo.guardar()

        assertEquals(
            EstadoDeCrearPerfil.Guardado(Perfil("u-1", "Daniela", "Pérez", setOf(JUGADOR, PADRE), "u-1/foto.jpg", FechaCivil(1990, 5, 10))),
            modelo.estado.value,
        )
    }

    @Test fun `CP-173 sin red muestra Reintentar y conserva lo llenado`() {
        val perfil = PerfilFalso().apply { error = ErrorDePerfil.SinConexion }
        val modelo = vm(perfil)
        modelo.elegirFoto(FotosDePrueba.jpeg)

        modelo.guardar()

        assertEquals(EstadoDeCrearPerfil.Error(ErrorDePerfil.SinConexion), modelo.estado.value)
        assertEquals("No pudimos crear tu perfil. Revisa tu conexión", TextosDePerfil.mensajeDe(ErrorDePerfil.SinConexion))
        assertEquals("Daniela", modelo.nombre.value)
        assertNotNull("la foto sigue en memoria", modelo.foto.value)

        perfil.error = null
        modelo.reintentar()

        assertTrue(modelo.estado.value.toString(), modelo.estado.value is EstadoDeCrearPerfil.Guardado)
    }

    @Test fun `CP-174a si ya existia muestra el perfil existente`() {
        val existente = Perfil("u-1", "Otro", "Dispositivo", setOf(FAN), null)
        val perfil = PerfilFalso().apply { this.existente = existente }
        val modelo = vm(perfil, tipos = setOf(FAN))

        modelo.guardar()

        assertEquals(EstadoDeCrearPerfil.Guardado(existente), modelo.estado.value)
        assertEquals(emptyList<Any>(), perfil.creados)
    }

    // C-05 · Fecha de nacimiento al crear el perfil (CP-222b, CP-230, CP-235b-c)

    @Test fun `CP-222b sin fecha no se guarda y se muestra FechaObligatoria`() {
        val perfil = PerfilFalso()
        val modelo = CrearPerfilViewModel(
            CrearPerfilUseCase(ValidadorDePerfil(), ProcesadorFalso(), perfil, MarcaFalsa(), RelojFijo()),
            DescargarFotoDePrecargaUseCase(DescargadorFalso()),
            DatosDePerfilPrecargados("Ana", "Ruiz", setOf(FAN), null),
            RelojFijo(),
        )

        modelo.guardar()

        assertEquals(EstadoDeCrearPerfil.Editando(listOf(ErrorDePerfil.FechaObligatoria)), modelo.estado.value)
        assertEquals(emptyList<Any>(), perfil.creados)
    }

    /** R-1: la fecha propuesta sale del reloj de la CDMX inyectado. */
    @Test fun `CP-235d la fecha propuesta usa el hoy de la CDMX`() {
        val modelo = CrearPerfilViewModel(
            CrearPerfilUseCase(ValidadorDePerfil(), ProcesadorFalso(), PerfilFalso(), MarcaFalsa(), RelojFijo()),
            DescargarFotoDePrecargaUseCase(DescargadorFalso()),
            DatosDePerfilPrecargados("Daniela", "Pérez", setOf(FAN), null),
            RelojFijo(FechaCivil(2026, 12, 14)),
        )

        assertEquals(FechaCivil(2008, 12, 14), modelo.fechaPropuesta)
    }

    @Test fun `CP-235c con menos de 13 se muestra el mensaje de C-10`() {
        val modelo = vm(tipos = setOf(FAN))
        modelo.elegirFecha(2014, 1, 1)

        modelo.guardar()

        assertTrue(modelo.esMenorDe13)
        assertEquals("Si tienes menos de 13 años, tu mamá, papá o tutor creará tu perfil (próximamente)", TextosDePerfil.mensajeDe(ErrorDePerfil.MenorDe13))
    }

    @Test fun `CP-230 con una fecha de menor Medico se desactiva y se puede quitar`() {
        val perfil = PerfilFalso()
        val modelo = vm(perfil, tipos = setOf(FAN, MEDICO))
        modelo.elegirFoto(FotosDePrueba.jpeg)
        modelo.elegirFecha(2011, 6, 1)
        assertFalse(modelo.medicoPermitido)

        modelo.guardar()
        assertEquals(EstadoDeCrearPerfil.Editando(listOf(ErrorDePerfil.MedicoMenorDeEdad)), modelo.estado.value)

        modelo.quitarMedico()
        modelo.guardar()

        assertEquals("sin Médico", setOf(FAN), perfil.creados.first().tipos)
        assertEquals(FechaCivil(2011, 6, 1), perfil.creados.first().fechaDeNacimiento)
    }

    /** R-4: «Médico · Solo para mayores de 18» con «Quitar Médico» solo con una fecha elegida que da menor (o con el error). */
    @Test fun `CP-230b el aviso de Medico solo aparece con una fecha de menor`() {
        val modelo = CrearPerfilViewModel(
            CrearPerfilUseCase(ValidadorDePerfil(), ProcesadorFalso(), PerfilFalso(), MarcaFalsa(), RelojFijo()),
            DescargarFotoDePrecargaUseCase(DescargadorFalso()),
            DatosDePerfilPrecargados("Ana", "Ruiz", setOf(FAN, MEDICO), null),
            RelojFijo(),
        )
        assertFalse("sin fecha no hay aviso", modelo.muestraAvisoDeMedicoSoloAdultos)

        modelo.elegirFecha(1990, 5, 10)
        assertFalse("adulto", modelo.muestraAvisoDeMedicoSoloAdultos)

        modelo.elegirFecha(2011, 6, 1)
        assertTrue("menor", modelo.muestraAvisoDeMedicoSoloAdultos)

        modelo.quitarMedico()
        assertFalse("sin Médico", modelo.muestraAvisoDeMedicoSoloAdultos)
    }

    @Test fun `CP-230b con el error MedicoMenorDeEdad se muestra el aviso`() {
        val modelo = vm(tipos = setOf(FAN, MEDICO))
        modelo.elegirFoto(FotosDePrueba.jpeg)
        modelo.elegirFecha(2011, 6, 1)

        modelo.guardar()

        assertEquals(EstadoDeCrearPerfil.Editando(listOf(ErrorDePerfil.MedicoMenorDeEdad)), modelo.estado.value)
        assertTrue(modelo.muestraAvisoDeMedicoSoloAdultos)
    }

    @Test fun `CP-235d Mi perfil del adulto muestra Vincular a mi hijo y el del menor Vincular a mi tutor`() {
        val adulto = MiPerfilViewModel(
            Perfil("u-1", "Laura", "Pérez", setOf(PADRE), null, FechaCivil(1990, 5, 10)),
            LeerFotoDePerfilUseCase(PerfilFalso()),
            RelojFijo(),
        )
        val tutela = TutelaFalsa()
        val perfilDelMenor = PerfilFalso().apply { existente = Perfil("m-1", "Mateo", "Ruiz", setOf(FAN), null, FechaCivil(2011, 6, 1)) }
        val menor = MiPerfilViewModel(
            perfilDelMenor.existente!!,
            LeerFotoDePerfilUseCase(PerfilFalso()),
            RelojFijo(),
            ObtenerEstadoDelMenorUseCase(perfilDelMenor, tutela, RelojFijo()),
        )

        menor.cargarEstadoDelMenor()

        assertEquals("Vincular a mi hijo", adulto.filaDeVincular)
        assertEquals("Vincular a mi tutor", menor.filaDeVincular)
        assertEquals("CP-234d", "Funcionas como Fan hasta que tu mamá, papá o tutor se vincule y te autorice", menor.avisoDelMenor)
        assertNull(adulto.avisoDelMenor)
    }

    @Test fun `CP-178 Mi perfil muestra nombre tipos en orden y la foto con la sesion`() {
        val perfil = Perfil("u-1", "Daniela", "Pérez", setOf(PADRE, JUGADOR), "u-1/f.jpg")
        val modelo = MiPerfilViewModel(perfil, LeerFotoDePerfilUseCase(PerfilFalso()))

        modelo.cargarFoto()

        assertEquals("Daniela Pérez", modelo.nombreCompleto)
        assertEquals(listOf(JUGADOR, PADRE), modelo.tipos)
        assertArrayEquals(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()), modelo.foto.value)
    }
}
