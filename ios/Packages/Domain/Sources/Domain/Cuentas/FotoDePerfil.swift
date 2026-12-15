// C-03 · La foto que elige la persona (`FotoOriginal`) y la que se sube (`FotoProcesada`: JPEG cuadrado de 512 px sin
// metadatos, ADR 0012). La descripción nunca imprime los bytes. Puro: sin Foundation.
// Espejo en Android: domain/.../cuentas/FotoDePerfil.kt.

public struct FotoOriginal: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public let bytes: [UInt8]
    /// `nil` si el archivo no es de un formato admitido (GIF, WebP…): el validador da `formatoNoAdmitido`.
    public let formato: FormatoDeFoto?

    public init(bytes: [UInt8], formato: FormatoDeFoto?) {
        self.bytes = bytes
        self.formato = formato
    }

    /// Detecta el formato por los primeros bytes.
    public init(bytes: [UInt8]) {
        self.init(bytes: bytes, formato: FormatoDeFoto.detectar(bytes))
    }

    public var description: String { "FotoOriginal(formato: \(formato?.rawValue ?? "no admitido"), bytes: \(bytes.count))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["formato": formato as Any, "bytes": bytes.count]) }
}

public struct FotoProcesada: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public let bytesJpeg: [UInt8]

    public init(bytesJpeg: [UInt8]) {
        self.bytesJpeg = bytesJpeg
    }

    public var description: String { "FotoProcesada(bytes: \(bytesJpeg.count))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["bytes": bytesJpeg.count]) }
}
