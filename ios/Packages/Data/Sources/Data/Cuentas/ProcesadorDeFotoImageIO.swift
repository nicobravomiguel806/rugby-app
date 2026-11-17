// C-03 · Procesado de la foto de perfil en el dispositivo (CA-5, ADR 0012). Decodifica JPEG, PNG o HEIC con la
// orientación aplicada, recorta automáticamente el cuadrado central (P-4), lo reduce (o amplía) a 512 × 512 y
// SIEMPRE lo vuelve a codificar como un JPEG nuevo sin copiar propiedades, aunque la original ya fuera JPEG (condición
// del PO para R-3). ImageIO escribe por su cuenta un bloque EXIF mínimo (espacio de color y dimensiones), así que al
// final se quitan todos los segmentos APP1 a APP15 y COM: la salida solo conserva JFIF (APP0) y la imagen.
// La foto original con GPS nunca sale del dispositivo.
// Espejo en Android: data/.../cuentas/ProcesadorDeFotoAndroid.kt.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Domain

public struct ProcesadorDeFotoImageIO: ProcesadorDeFoto {
    /// Calidad del JPEG de salida. Con 512 px la foto pesa decenas de KB.
    static let calidad = 0.85

    public init() {}

    public func procesar(_ foto: FotoOriginal) throws -> FotoProcesada {
        let lado = ValidadorDePerfil.ladoDeFoto
        guard let fuente = CGImageSourceCreateWithData(Foundation.Data(foto.bytes) as CFData, nil),
              CGImageSourceGetCount(fuente) > 0,
              let orientada = Self.decodificarOrientada(fuente, ladoMinimo: lado),
              let cuadrada = Self.recortarCuadradoCentral(orientada),
              let reducida = Self.escalar(cuadrada, a: lado),
              let jpeg = Self.codificarJpegSinMetadatos(reducida) else {
            throw ErrorDePerfil.fotoNoProcesable
        }
        return FotoProcesada(bytesJpeg: jpeg)
    }

    /// Decodifica con la orientación EXIF aplicada y sin pasar del tamaño necesario: el lado corto queda en `ladoMinimo`
    /// o más (así una foto de 48 MP no se decodifica entera).
    static func decodificarOrientada(_ fuente: CGImageSource, ladoMinimo: Int) -> CGImage? {
        guard let propiedades = CGImageSourceCopyPropertiesAtIndex(fuente, 0, nil) as? [CFString: Any],
              let ancho = (propiedades[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let alto = (propiedades[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              ancho > 0, alto > 0 else { return nil }
        let largo = max(ancho, alto), corto = min(ancho, alto)
        let maximo = min(largo, (Double(ladoMinimo) * largo / corto).rounded(.up))
        let opciones: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maximo),
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(fuente, 0, opciones as CFDictionary)
    }

    static func recortarCuadradoCentral(_ imagen: CGImage) -> CGImage? {
        let lado = min(imagen.width, imagen.height)
        let x = (imagen.width - lado) / 2, y = (imagen.height - lado) / 2
        return imagen.cropping(to: CGRect(x: x, y: y, width: lado, height: lado))
    }

    /// Dibuja en un lienzo nuevo sRGB sin alfa: el resultado no hereda nada de la imagen original.
    static func escalar(_ imagen: CGImage, a lado: Int) -> CGImage? {
        guard let espacio = CGColorSpace(name: CGColorSpace.sRGB),
              let contexto = CGContext(data: nil, width: lado, height: lado, bitsPerComponent: 8, bytesPerRow: 0,
                                       space: espacio, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        contexto.interpolationQuality = .high
        contexto.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        contexto.fill(CGRect(x: 0, y: 0, width: lado, height: lado))
        contexto.draw(imagen, in: CGRect(x: 0, y: 0, width: lado, height: lado))
        return contexto.makeImage()
    }

    /// JPEG nuevo: solo la calidad como propiedad; no se copian EXIF, GPS ni TIFF de la original.
    static func codificarJpegSinMetadatos(_ imagen: CGImage) -> [UInt8]? {
        let salida = NSMutableData()
        guard let destino = CGImageDestinationCreateWithData(salida, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        let propiedades: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: calidad]
        CGImageDestinationAddImage(destino, imagen, propiedades as CFDictionary)
        guard CGImageDestinationFinalize(destino) else { return nil }
        return quitarSegmentosDeMetadatos([UInt8](salida as Foundation.Data))
    }

    /// Recorre los segmentos del JPEG hasta el inicio de la imagen (SOS) y quita APP1…APP15 (EXIF, XMP, ICC, IPTC…) y
    /// COM. `nil` si el JPEG está mal formado.
    static func quitarSegmentosDeMetadatos(_ jpeg: [UInt8]) -> [UInt8]? {
        guard jpeg.count >= 4, jpeg[0] == 0xFF, jpeg[1] == 0xD8 else { return nil }
        var salida: [UInt8] = [0xFF, 0xD8]
        var i = 2
        while i + 4 <= jpeg.count {
            guard jpeg[i] == 0xFF else { return nil }
            let marcador = jpeg[i + 1]
            if marcador == 0xDA {  // SOS: de aquí al final son los datos de la imagen.
                salida += jpeg[i...]
                return salida
            }
            let longitud = Int(jpeg[i + 2]) << 8 | Int(jpeg[i + 3])
            let fin = i + 2 + longitud
            guard longitud >= 2, fin <= jpeg.count else { return nil }
            let esMetadato = (0xE1...0xEF).contains(marcador) || marcador == 0xFE
            if !esMetadato { salida += jpeg[i..<fin] }
            i = fin
        }
        return nil
    }
}
