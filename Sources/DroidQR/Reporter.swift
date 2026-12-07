import AppKit
import SwiftUI
import DroidQRCore

/// 화면을 창 없이 이미지로 그려 눈으로 확인할 수 있게 한다.
enum Snapshot {
    @MainActor
    static func image<V: View>(of view: V, size: CGSize) -> NSImage? {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2
        return renderer.nsImage
    }

    static func pngData(_ image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    static func distinctColorCount(_ image: NSImage, step: Int = 4) -> Int {
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return 0 }
        var seen = Set<Int>()
        var y = 0
        while y < rep.pixelsHigh {
            var x = 0
            while x < rep.pixelsWide {
                if let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) {
                    let r = Int((color.redComponent * 255).rounded())
                    let g = Int((color.greenComponent * 255).rounded())
                    let b = Int((color.blueComponent * 255).rounded())
                    seen.insert((r << 16) | (g << 8) | b)
                }
                x += step
            }
            y += step
        }
        return seen.count
    }
}

/// 앱 화면 세 장과 QR 실물을 `--render-shots <폴더>` 로 저장한다.
@MainActor
enum Reporter {
    static func renderShots(to directory: String) -> Int32 {
        let url = URL(fileURLWithPath: directory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)

        let model = AppModel(preview: true)
        var failures: [String] = []

        func shoot(_ name: String, size: CGSize, view: AnyView) {
            guard let image = Snapshot.image(of: view, size: size) else {
                failures.append(name)
                print("FAIL 이미지를 만들지 못했습니다 — \(name)")
                return
            }
            guard let data = Snapshot.pngData(image) else {
                failures.append(name)
                print("FAIL PNG 로 바꾸지 못했습니다 — \(name)")
                return
            }
            do {
                try data.write(to: url.appendingPathComponent("\(name).png"))
            } catch {
                failures.append(name)
                print("FAIL 저장하지 못했습니다 — \(name): \(error.localizedDescription)")
                return
            }
            let colors = Snapshot.distinctColorCount(image)
            print("INFO \(name).png \(Int(size.width))×\(Int(size.height))pt · 고유색 \(colors)")
            if colors < 40 {
                failures.append(name)
                print("FAIL 화면이 거의 비어 있습니다 — \(name)")
            }
        }

        model.section = .connect
        shoot("01-connect", size: CGSize(width: 1000, height: 700), view: AnyView(RootView(model: model)))

        model.section = .pairing
        shoot("02-pairing", size: CGSize(width: 1000, height: 700), view: AnyView(RootView(model: model)))

        model.section = .guide
        shoot("03-guide", size: CGSize(width: 1000, height: 700), view: AnyView(RootView(model: model)))
        shoot("03b-guide-full", size: CGSize(width: 1000, height: 1580), view: AnyView(RootView(model: model)))

        if let qr = model.qrImage, let data = Snapshot.pngData(qr) {
            try? data.write(to: url.appendingPathComponent("04-qr.png"))
            print("INFO 04-qr.png \(Int(qr.size.width))×\(Int(qr.size.height))px · payload \(model.qrPayload)")
        } else {
            failures.append("04-qr")
            print("FAIL QR 이미지를 만들지 못했습니다")
        }

        print(failures.isEmpty ? "SHOTS OK" : "SHOTS FAILED (\(failures.count))")
        return failures.isEmpty ? 0 : 1
    }
}
