// C-05 · Puerto de la tutela en el servidor (RPC `generar_codigo_de_vinculo`, `vincular_con_codigo`, `autorizar_menor`,
// `mis_vinculos`, `corregir_fecha_de_nacimiento_del_menor` y `aprobar_foto_del_menor`; ADR 0015). Actúa siempre sobre
// el usuario de la sesión (`auth.uid()`). Lanza `ErrorDeTutela`. Implementación: Data/Cuentas/RepositorioDeTutelaSupabase.
// Espejo en Android: domain/.../cuentas/RepositorioDeTutela.kt.

public protocol RepositorioDeTutela: Sendable {
    /// El código vigente del usuario, o uno nuevo (dos dispositivos reciben el mismo, P-11).
    func generarCodigo() async throws -> CodigoGenerado
    func vincular(_ codigo: CodigoDeVinculo) async throws -> ResultadoDeVincular
    /// Acepta el aviso en nombre del menor. `false` si ya estaba aceptado (idempotente).
    func autorizar(menorId: String, versionDelAviso: String) async throws -> Bool
    func misVinculos() async throws -> [Vinculo]
    func corregirFecha(menorId: String, fecha: FechaCivil) async throws
    /// D-6 · La ruta de la foto actual del menor (`profiles.photo_path`, con la RLS de siempre), o `nil` si no tiene (H-1).
    func rutaDeFotoDelMenor(menorId: String) async throws -> String?
    /// D-6 · El tutor aprueba la foto del menor que vio (`ruta`, P-4). Si el menor la cambió: `fotoCambio` (H-1).
    func aprobarFoto(menorId: String, ruta: String) async throws
}
