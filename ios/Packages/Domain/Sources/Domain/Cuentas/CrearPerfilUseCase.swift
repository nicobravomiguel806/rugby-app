// C-03 · Crear el perfil, todo o nada (CA-1, CA-5, CA-8, CA-9; domain-model.md §1). Orden fijo (C-03 §3.2):
// 1. valida (sin red); 2. si ya hay perfil, lo devuelve sin subir nada; 3. procesa y sube la foto; 4. llama a la RPC.
// Si la RPC falla, intenta borrar la foto subida y propaga el error original. Si otro dispositivo ganó, borra la foto
// propia (si no es la guardada) y devuelve el perfil existente. En los dos resultados guarda la marca de P-2.
// C-05 · Valida también la fecha de nacimiento (D-1, D-3) y Médico solo para adultos (D-13) con el «hoy» de la CDMX, y
// la marca solo se guarda si el perfil tiene fecha (CP-222c).
// Espejo en Android: domain/.../cuentas/CrearPerfilUseCase.kt.

public struct CrearPerfilUseCase: Sendable {
    private let validador: ValidadorDePerfil
    private let procesador: ProcesadorDeFoto
    private let repositorio: RepositorioDePerfil
    private let marca: MarcaDePerfilConfirmado
    private let reloj: RelojCivil

    public init(
        validador: ValidadorDePerfil,
        procesador: ProcesadorDeFoto,
        repositorio: RepositorioDePerfil,
        marca: MarcaDePerfilConfirmado,
        reloj: RelojCivil
    ) {
        self.validador = validador
        self.procesador = procesador
        self.repositorio = repositorio
        self.marca = marca
        self.reloj = reloj
    }

    /// Lanza `ErroresDeValidacionDePerfil`, o el `ErrorDePerfil` del procesador o del repositorio.
    public func ejecutar(_ datos: DatosDePerfil) async throws -> ResultadoDeCrearPerfil {
        let errores = validador.validar(datos, hoy: reloj.hoyEnMexico())
        guard errores.isEmpty else { throw ErroresDeValidacionDePerfil(errores: errores) }

        if let existente = try await repositorio.perfilPropio() {
            await guardarMarca(existente)
            return .yaExistia(existente)
        }

        var ruta: String?
        if let foto = datos.foto {
            ruta = try await repositorio.subirFoto(procesador.procesar(foto))
        }

        let guardado: PerfilGuardado
        do {
            guardado = try await repositorio.crearPerfil(validador.normalizar(datos), rutaDeFoto: ruta)
        } catch {
            if let ruta { try? await repositorio.borrarFoto(ruta: ruta) }
            throw error
        }

        await guardarMarca(guardado.perfil)
        guard guardado.creado else {
            if let ruta, ruta != guardado.perfil.rutaDeFoto { try? await repositorio.borrarFoto(ruta: ruta) }
            return .yaExistia(guardado.perfil)
        }
        return .creado(guardado.perfil)
    }

    /// C-05 · Sin fecha no hay marca: el arranque sin red no debe saltarse la pantalla de la fecha.
    private func guardarMarca(_ perfil: Perfil) async {
        if perfil.fechaDeNacimiento != nil { await marca.guardar(usuarioId: perfil.usuarioId) }
    }
}
