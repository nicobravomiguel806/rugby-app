// C-03 · Formatos de foto admitidos (CA-5): JPEG, PNG y HEIC. Cualquier otro (GIF, WebP…) no se admite.
// `detectar` reconoce el formato por los primeros bytes del archivo, no por la extensión ni por lo que diga el selector.
// Puro: sin Foundation. Espejo en Android: domain/.../cuentas/FormatoDeFoto.kt.

public enum FormatoDeFoto: String, CaseIterable, Equatable, Sendable {
    case jpeg
    case png
    case heic

    /// Marcas `ftyp` de un HEIF/HEIC (la que pone el iPhone es `heic`).
    static let marcasHeic: Set<String> = ["heic", "heix", "heim", "heis", "hevc", "hevx", "mif1", "msf1"]

    /// El formato admitido de estos bytes, o `nil` si no es JPEG, PNG ni HEIC.
    public static func detectar(_ bytes: [UInt8]) -> FormatoDeFoto? {
        if bytes.starts(with: [0xFF, 0xD8, 0xFF]) { return .jpeg }
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) { return .png }
        if bytes.count >= 12, Array(bytes[4..<8]) == Array("ftyp".utf8) {
            let marca = String(decoding: bytes[8..<12], as: UTF8.self)
            if marcasHeic.contains(marca) { return .heic }
        }
        return nil
    }
}
