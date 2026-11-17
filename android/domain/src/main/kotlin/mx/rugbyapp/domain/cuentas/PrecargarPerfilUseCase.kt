package mx.rugbyapp.domain.cuentas

/**
 * C-03 · Precarga del formulario (CA-2, CA-4, P-5): Fan marcado; nombre y apellidos por separado si la cuenta los trae
 * (Google `given_name` / `family_name`; basta el nombre de pila); si no, el nombre completo va entero a «Nombre» y
 * «Apellidos» queda vacío, sin partir el nombre. La foto de Google llega como URL y la baja Data.
 * Espejo en iOS: Domain/Cuentas/PrecargarPerfilUseCase.swift.
 */
class PrecargarPerfilUseCase {
    fun ejecutar(sesion: Sesion): DatosDePerfilPrecargados {
        val nombreDePila = TextoDeUsuario.recortar(sesion.nombreDePila ?: "")
        val apellidos = TextoDeUsuario.recortar(sesion.apellidos ?: "")
        val porSeparado = nombreDePila.isNotEmpty()
        return DatosDePerfilPrecargados(
            nombre = if (porSeparado) nombreDePila else TextoDeUsuario.recortar(sesion.nombre ?: ""),
            apellidos = if (porSeparado) apellidos else "",
            tipos = setOf(TipoDePerfil.FAN),
            urlDeFoto = sesion.urlDeFoto,
        )
    }
}
