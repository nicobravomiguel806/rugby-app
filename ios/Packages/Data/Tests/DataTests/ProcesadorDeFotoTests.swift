import CoreGraphics
import Foundation
import ImageIO
import XCTest
import Domain
@testable import Data

/// C-03 · CP-172c-f: la foto procesada es un JPEG nuevo de 512 × 512, del cuadrado central y sin metadatos.
/// Fotos de prueba en Recursos/: `foto-con-gps.jpg` y `.heic` (800 × 600 con GPS, EXIF y TIFF; bandas roja | verde |
/// azul de 100 | 600 | 100 px) y `foto-vertical.png` (300 × 500; bandas arriba roja y abajo azul de 100 px).
/// Mismos casos que android/app/src/androidTest/kotlin/mx/rugbyapp/app/ProcesadorDeFotoTest.kt.
final class ProcesadorDeFotoTests: XCTestCase {
    private let procesador = ProcesadorDeFotoImageIO()

    private func recurso(_ nombre: String) throws -> [UInt8] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Recursos/" + nombre, withExtension: nil), "falta \(nombre)")
        return [UInt8](try Foundation.Data(contentsOf: url))
    }

    private func propiedades(_ bytes: [UInt8]) throws -> [CFString: Any] {
        let fuente = try XCTUnwrap(CGImageSourceCreateWithData(Foundation.Data(bytes) as CFData, nil))
        return try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(fuente, 0, nil) as? [CFString: Any])
    }

    private func imagen(_ bytes: [UInt8]) throws -> CGImage {
        let fuente = try XCTUnwrap(CGImageSourceCreateWithData(Foundation.Data(bytes) as CFData, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(fuente, 0, nil))
    }

    /// Color (r, g, b) de un píxel, leído en un lienzo sRGB.
    private func color(_ imagen: CGImage, x: Int, y: Int) -> (r: Int, g: Int, b: Int) {
        var pixel = [UInt8](repeating: 0, count: 4)
        let contexto = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                 space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        // CoreGraphics tiene el origen abajo a la izquierda; `y` se cuenta desde arriba.
        contexto.draw(imagen, in: CGRect(x: -x, y: -(imagen.height - 1 - y), width: imagen.width, height: imagen.height))
        return (Int(pixel[0]), Int(pixel[1]), Int(pixel[2]))
    }

    private func esVerde(_ c: (r: Int, g: Int, b: Int)) -> Bool { c.g > 180 && c.r < 80 && c.b < 80 }

    private func sinMetadatos(_ bytes: [UInt8], file: StaticString = #filePath, line: UInt = #line) throws {
        let p = try propiedades(bytes)
        XCTAssertNil(p[kCGImagePropertyGPSDictionary], "sin GPS", file: file, line: line)
        XCTAssertNil(p[kCGImagePropertyExifDictionary], "sin EXIF", file: file, line: line)
        XCTAssertNil(p[kCGImagePropertyTIFFDictionary], "sin TIFF", file: file, line: line)
        // Ni un segmento APP1 «Exif» en los bytes.
        let marca: [UInt8] = Array("Exif".utf8) + [0, 0]
        let tieneExif = bytes.count >= marca.count && (0...(bytes.count - marca.count)).contains { Array(bytes[$0..<$0 + marca.count]) == marca }
        XCTAssertFalse(tieneExif, "sin segmento Exif", file: file, line: line)
    }

    func test_CP172d_lasFotosDePruebaSiTraenGPS() throws {
        for nombre in ["foto-con-gps.jpg", "foto-con-gps.heic"] {
            let gps = try XCTUnwrap(try propiedades(try recurso(nombre))[kCGImagePropertyGPSDictionary] as? [CFString: Any], nombre)
            XCTAssertNotNil(gps[kCGImagePropertyGPSLatitude], nombre)
        }
    }

    func test_CP172c_laProcesadaEsUnJpegCuadradoDe512() throws {
        for nombre in ["foto-con-gps.jpg", "foto-con-gps.heic", "foto-vertical.png"] {
            let salida = try procesador.procesar(FotoOriginal(bytes: try recurso(nombre)))
            XCTAssertEqual(FormatoDeFoto.detectar(salida.bytesJpeg), .jpeg, nombre)
            let img = try imagen(salida.bytesJpeg)
            XCTAssertEqual(img.width, 512, nombre)
            XCTAssertEqual(img.height, 512, nombre)
        }
    }

    func test_CP172d_laProcesadaNoTieneExifNiGPS() throws {
        for nombre in ["foto-con-gps.jpg", "foto-con-gps.heic", "foto-vertical.png"] {
            try sinMetadatos(try procesador.procesar(FotoOriginal(bytes: try recurso(nombre))).bytesJpeg)
        }
    }

    func test_CP172e_unJpegOriginalTambienSeRecodifica() throws {
        let original = try recurso("foto-con-gps.jpg")

        let salida = try procesador.procesar(FotoOriginal(bytes: original)).bytesJpeg

        XCTAssertNotEqual(salida, original, "no devuelve los bytes originales")
        let img = try imagen(salida)
        XCTAssertEqual([img.width, img.height], [512, 512])
        try sinMetadatos(salida)
    }

    func test_CP172f_elRecorteEsElCuadradoCentral() throws {
        for nombre in ["foto-con-gps.jpg", "foto-con-gps.heic", "foto-vertical.png"] {
            let img = try imagen(try procesador.procesar(FotoOriginal(bytes: try recurso(nombre))).bytesJpeg)
            // Las bandas roja y azul quedan fuera del cuadrado central: los bordes y el centro son verdes.
            for (x, y) in [(256, 256), (4, 256), (507, 256), (256, 4), (256, 507), (4, 4), (507, 507)] {
                let c = color(img, x: x, y: y)
                XCTAssertTrue(esVerde(c), "\(nombre) (\(x), \(y)) = \(c)")
            }
        }
    }

    func test_CP172d_quitarSegmentosDeMetadatosDejaSoloJfifYLaImagen() {
        let jpeg: [UInt8] = [0xFF, 0xD8,
                             0xFF, 0xE0, 0x00, 0x04, 0x4A, 0x46,        // APP0 (JFIF): se queda
                             0xFF, 0xE1, 0x00, 0x04, 0x45, 0x78,        // APP1 (EXIF): se va
                             0xFF, 0xE2, 0x00, 0x03, 0x49,              // APP2 (ICC): se va
                             0xFF, 0xFE, 0x00, 0x03, 0x43,              // COM: se va
                             0xFF, 0xDB, 0x00, 0x03, 0x01,              // DQT: se queda
                             0xFF, 0xDA, 0x00, 0x02, 0x11, 0x22, 0xFF, 0xD9]
        XCTAssertEqual(ProcesadorDeFotoImageIO.quitarSegmentosDeMetadatos(jpeg),
                       [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x04, 0x4A, 0x46, 0xFF, 0xDB, 0x00, 0x03, 0x01,
                        0xFF, 0xDA, 0x00, 0x02, 0x11, 0x22, 0xFF, 0xD9])
        XCTAssertNil(ProcesadorDeFotoImageIO.quitarSegmentosDeMetadatos([0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x40, 0x00, 0x00]))
    }

    func test_CP172_unArchivoQueNoEsImagenEsFotoNoProcesable() {
        XCTAssertThrowsError(try procesador.procesar(FotoOriginal(bytes: [0xFF, 0xD8, 0xFF, 0x00, 0x01]))) { error in
            XCTAssertEqual(error as? ErrorDePerfil, .fotoNoProcesable)
        }
        XCTAssertThrowsError(try procesador.procesar(FotoOriginal(bytes: [])))
    }
}
