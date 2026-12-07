import AppKit
import SwiftUI
import DroidQRCore

/// 화면을 창 없이 이미지로 그려 눈으로 확인할 수 있게 한다.
///
/// 원격 macOS 러너에는 화면이 없어서 한 가지 방법만 믿을 수 없다.
/// ImageRenderer · NSHostingView(cacheDisplay) · 레이어 렌더를 모두 시도해
/// 실제로 픽셀이 가장 많이 그려진 결과를 쓴다.
enum Snapshot {
    struct StrategyResult {
        let name: String
        let image: NSImage
        let colors: Int
    }

    @MainActor
    static func image<V: View>(of view: V, size: CGSize) -> NSImage? {
        let framed = AnyView(view.frame(width: size.width, height: size.height))
        var results: [StrategyResult] = []

        if let rendered = viaImageRenderer(framed, size: size) {
            results.append(StrategyResult(name: "ImageRenderer", image: rendered, colors: distinctColorCount(rendered)))
        }
        if let hosted = viaHostingView(framed, size: size) {
            for item in hosted {
                results.append(StrategyResult(name: item.0, image: item.1, colors: distinctColorCount(item.1)))
            }
        }

        for result in results {
            print("INFO 렌더 \(result.name) · 고유색 \(result.colors)")
        }
        guard let best = results.max(by: { $0.colors < $1.colors }) else { return nil }
        print("INFO 렌더 채택 \(best.name) · 고유색 \(best.colors)")
        return best.image
    }

    // MARK: 방법들

    @MainActor
    private static func viaImageRenderer(_ view: AnyView, size: CGSize) -> NSImage? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(width: size.width, height: size.height)
        return renderer.nsImage
    }

    @MainActor
    private static func viaHostingView(_ view: AnyView, size: CGSize, scale: CGFloat = 2) -> [(String, NSImage)]? {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.wantsLayer = true

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.setFrameOrigin(NSPoint(x: -30000, y: -30000))
        window.orderFrontRegardless()

        hosting.needsLayout = true
        hosting.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        // SwiftUI 는 첫 레이아웃을 다음 런루프에 마무리한다.
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        hosting.layoutSubtreeIfNeeded()
        hosting.displayIfNeeded()

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width * scale),
            pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            window.orderOut(nil)
            return nil
        }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        var results: [(String, NSImage)] = []
        let cached = NSImage(size: size)
        cached.addRepresentation(rep)
        results.append(("NSHostingView", cached))

        if let layer = hosting.layer,
           let context = CGContext(
               data: nil,
               width: Int(size.width * scale),
               height: Int(size.height * scale),
               bitsPerComponent: 8,
               bytesPerRow: 0,
               space: CGColorSpaceCreateDeviceRGB(),
               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
           ) {
            context.scaleBy(x: scale, y: scale)
            layer.render(in: context)
            if let cgImage = context.makeImage() {
                results.append(("layer", NSImage(cgImage: cgImage, size: size)))
            }
        }

        window.orderOut(nil)
        window.contentView = nil
        return results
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
