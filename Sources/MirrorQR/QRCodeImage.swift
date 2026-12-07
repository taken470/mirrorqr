import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import MirrorQRCore

/// QR 페이로드를 화면에 그릴 이미지로 만든다. 모듈 경계가 뭉개지지 않도록
/// 흰 여백(쿼리트 존)을 넣고 정수배로 확대한 비트맵을 돌려준다.
enum QRCodeImage {
    static func make(_ payload: String, moduleScale: CGFloat = 8, quietModules: CGFloat = 4) -> NSImage? {
        guard let data = payload.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "H"
        guard let output = filter.outputImage else { return nil }

        let modules = output.extent.size
        let scale = max(moduleScale, 1)
        let quiet = quietModules * scale
        let width = modules.width * scale + quiet * 2
        let height = modules.height * scale + quiet * 2

        let background = CIImage(color: CIColor.white).cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .transformed(by: CGAffineTransform(translationX: quiet, y: quiet))
        let composed = scaled.composited(over: background)

        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let cgImage = context.createCGImage(composed, from: composed.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
    }
}
