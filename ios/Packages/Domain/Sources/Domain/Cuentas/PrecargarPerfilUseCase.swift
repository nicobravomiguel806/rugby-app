// C-03 · Precarga del formulario (CA-2, CA-4, P-5): Fan marcado; nombre y apellidos por separado si la cuenta los trae
// (Google `given_name` / `family_name`; basta el nombre de pila); si no, el nombre completo va entero a «Nombre» y «Apellidos» queda vacío, sin
// partir el nombre. La foto de Google llega como URL y la baja Data. Espejo en Android: domain/.../cuentas/PrecargarPerfilUseCase.kt.

public struct PrecargarPerfilUseCase: Sendable {
    public init() {}

    public func ejecutar(sesion: Sesion) -> DatosDePerfilPrecargados {
        let nombreDePila = TextoDeUsuario.recortar(sesion.nombreDePila ?? "")
        let apellidos = TextoDeUsuario.recortar(sesion.apellidos ?? "")
        let porSeparado = !nombreDePila.isEmpty
        return DatosDePerfilPrecargados(
            nombre: porSeparado ? nombreDePila : TextoDeUsuario.recortar(sesion.nombre ?? ""),
            apellidos: porSeparado ? apellidos : "",
            tipos: [.fan],
            urlDeFoto: sesion.urlDeFoto
        )
    }
}
