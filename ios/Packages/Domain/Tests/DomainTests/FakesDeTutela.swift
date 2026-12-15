import XCTest
@testable import Domain

// C-05 · Fakes de la tutela: el reloj civil fijo y el repositorio que imita al servidor (ADR 0015).
// Espejo en Android: domain/src/test/.../cuentas/FakesDeTutela.kt.

struct RelojCivilFijo: RelojCivil {
    let hoy: FechaCivil
    init(_ hoy: FechaCivil) { self.hoy = hoy }
    func hoyEnMexico() -> FechaCivil { hoy }
}

/// «Hoy» de las pruebas: 2026-12-14.
let hoyDePrueba = FechaCivil(anio: 2026, mes: 12, dia: 14)
/// Un adulto (36 años) y un menor de 15 en `hoyDePrueba`.
let fechaDeAdulto = FechaCivil(anio: 1990, mes: 5, dia: 10)
let fechaDeMenor = FechaCivil(anio: 2011, mes: 6, dia: 1)

final class RepositorioDeTutelaFalso: RepositorioDeTutela, @unchecked Sendable {
    private let candado = NSLock()
    let bitacora: Bitacora
    /// Códigos que el "servidor" conoce y con quién vinculan.
    var codigos: [String: Vinculo] = [:]
    /// Códigos ya canjeados por la cuenta de la sesión.
    private(set) var canjeados: Set<String> = []
    var errorAlVincular: ErrorDeTutela?
    /// Respuesta perdida: el servidor vincula, pero la llamada lanza este error.
    var errorTrasVincular: ErrorDeTutela?
    var codigoVigente: CodigoGenerado?
    var errorAlGenerar: ErrorDeTutela?
    var errorAlAutorizar: ErrorDeTutela?
    private(set) var consentimientos: [String] = []
    private(set) var versionesRecibidas: [String] = []
    var vinculos: [Vinculo] = []
    var errorAlListar: ErrorDeTutela?
    var errorAlCorregir: ErrorDeTutela?
    private(set) var fechasCorregidas: [FechaCivil] = []
    var errorAlAprobarFoto: ErrorDeTutela?
    private(set) var fotosAprobadas: [String] = []

    init(bitacora: Bitacora = Bitacora()) {
        self.bitacora = bitacora
    }

    func generarCodigo() async throws -> CodigoGenerado {
        bitacora.anotar("generarCodigo")
        if let errorAlGenerar { throw errorAlGenerar }
        return try candado.withLock {
            if let codigoVigente { return codigoVigente }
            let nuevo = CodigoGenerado(codigo: try CodigoDeVinculo.desde("ABC234"), vence: Date(timeIntervalSince1970: 1_800_000_000))
            codigoVigente = nuevo
            return nuevo
        }
    }

    func vincular(_ codigo: CodigoDeVinculo) async throws -> ResultadoDeVincular {
        bitacora.anotar("vincular(\(codigo.valor))")
        if let errorAlVincular { throw errorAlVincular }
        let resultado: ResultadoDeVincular? = candado.withLock {
            guard let vinculo = codigos[codigo.valor] else { return nil }
            if canjeados.contains(codigo.valor) { return .yaVinculados(vinculo) }
            canjeados.insert(codigo.valor)
            return .vinculados(vinculo)
        }
        guard let resultado else { throw ErrorDeTutela.codigoInvalido }
        if let errorTrasVincular { throw errorTrasVincular }
        return resultado
    }

    func autorizar(menorId: String, versionDelAviso: String) async throws -> Bool {
        bitacora.anotar("autorizar(\(menorId))")
        if let errorAlAutorizar { throw errorAlAutorizar }
        return candado.withLock {
            versionesRecibidas.append(versionDelAviso)
            let llave = "\(menorId)/\(versionDelAviso)"
            if consentimientos.contains(llave) { return false }
            consentimientos.append(llave)
            return true
        }
    }

    func misVinculos() async throws -> [Vinculo] {
        bitacora.anotar("misVinculos")
        if let errorAlListar { throw errorAlListar }
        return candado.withLock { vinculos }
    }

    func corregirFecha(menorId: String, fecha: FechaCivil) async throws {
        bitacora.anotar("corregirFecha(\(menorId),\(fecha))")
        if let errorAlCorregir { throw errorAlCorregir }
        candado.withLock { fechasCorregidas.append(fecha) }
    }

    func aprobarFoto(menorId: String) async throws {
        bitacora.anotar("aprobarFoto(\(menorId))")
        if let errorAlAprobarFoto { throw errorAlAprobarFoto }
        candado.withLock { fotosAprobadas.append(menorId) }
    }
}

/// Espera el error de un bloque `async throws`.
func errorDe<T>(_ bloque: () async throws -> T, file: StaticString = #filePath, line: UInt = #line) async -> Error? {
    do {
        let valor = try await bloque()
        XCTFail("Se esperaba un error y llegó \(valor)", file: file, line: line)
        return nil
    } catch {
        return error
    }
}
