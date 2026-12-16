package mx.rugbyapp.domain.cuentas

/**
 * C-05 · Puerto de la tutela en el servidor (RPC `generar_codigo_de_vinculo`, `vincular_con_codigo`, `autorizar_menor`,
 * `mis_vinculos`, `corregir_fecha_de_nacimiento_del_menor` y `aprobar_foto_del_menor`; ADR 0015). Actúa siempre sobre
 * el usuario de la sesión (`auth.uid()`). Lanza `ErrorDeTutela`. Implementación: :data/cuentas/RepositorioDeTutelaSupabase.
 * Espejo en iOS: Domain/Cuentas/RepositorioDeTutela.swift.
 */
interface RepositorioDeTutela {
    /** El código vigente del usuario, o uno nuevo (dos dispositivos reciben el mismo, P-11). */
    suspend fun generarCodigo(): CodigoGenerado
    suspend fun vincular(codigo: CodigoDeVinculo): ResultadoDeVincular
    /** Acepta el aviso en nombre del menor. `false` si ya estaba aceptado (idempotente). */
    suspend fun autorizar(menorId: String, versionDelAviso: String): Boolean
    suspend fun misVinculos(): List<Vinculo>
    suspend fun corregirFecha(menorId: String, fecha: FechaCivil)
    /** D-6 · La ruta de la foto actual del menor (`profiles.photo_path`, con la RLS de siempre), o `null` si no tiene (H-1). */
    suspend fun rutaDeFotoDelMenor(menorId: String): String?
    /** D-6 · El tutor aprueba la foto del menor que vio (`ruta`, P-4). Si el menor la cambió: `FotoCambio` (H-1). */
    suspend fun aprobarFoto(menorId: String, ruta: String)
}
