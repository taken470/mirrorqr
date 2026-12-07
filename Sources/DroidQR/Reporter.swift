import AppKit
import SwiftUI
import DroidQRCore

/// 화면을 창 없이 이미지로 그려 눈으로 확인할 수 있게 한다.
///
/// 원격 macOS 러너에는 화면이 없어서 한 가지 방법만 믿을 수 없다.
/// SwiftUI 가 직접 그리는 ImageRenderer 를 우선 쓰고, 그것이 비어 있으면
/// NSHostingView + cacheDisplay 로 그린다. 두 결과를 모두 남겨 눈으로 대조한다.
enum Snapshot {
    struct Result {
        let name: String
        let image: NSImage
        let colors: Int
    }

    /// 여러 방법으로 그려 보고, 실제로 픽셀이 그려진 것들을 돌려준다.
    @MainActor
    static func candidates<V: View>(of view: V, size: CGSize) -> [Result] {
        let framed = AnyView(view.frame(width: size.width, height: size.height))
        var results: [Result] = []

        if let rendered = viaImageRenderer(framed, size: size) {
            results.append(Result(name: "imag", image: rendered, colors: distinctColorCount(rendered)))
        }
        if let hosted = viaHostingView(framed, size: size) {
            results.append(Result(name: "hosting", image: hosted, colors: distinctColorCount(hosted)))
        }
        for result in results {
            print("INFO 렌더 \(result.name) · 고유색 \(result.colors)")
        }
        return results
    }

    /// 화면에 쓸 대표 이미지: NSHostingView(실제 컨트롤까지 그려짐)를 우선 쓰고,
    /// 비어 있으면 ImageRenderer 결과를 쓴다.
    @MainActor
    static func image<V: View>(of view: V, size: CGSize) -> NSImage? {
        let results = candidates(of: view, size: size)
        if let hosted = results.first(where: { $0.name == "hosting" }), hosted.colors >= 60 {
            print("INFO 렌더 채택 hosting · 고유색 \(hosted.colors)")
            return hosted.image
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
    private static func viaHostingView(_ view: AnyView, size: CGSize, scale: CGFloat = 2) -> NSImage? {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)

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

        defer {
            window.orderOut(nil)
            window.contentView = nil
        }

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
            return nil
        }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        let image = NSImage(size: size)
        image.addRepresentation(rep)
        return image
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
            let results = Snapshot.candidates(of: view, size: size)
            guard !results.isEmpty else {
                failures.append(name)
                print("FAIL 이미지를 만들지 못했습니다 — \(name)")
                return
            }
            let primary = results.first(where: { $0.name == "hosting" && $0.colors >= 60 })
                ?? results.max(by: { $0.colors < $1.colors })!

            guard let data = Snapshot.pngData(primary.image) else {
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
            print("INFO \(name).png \(Int(size.width))×\(Int(size.height))pt · \(primary.name) · 고유색 \(primary.colors)")
            if primary.colors < 60 {
                failures.append(name)
                print("FAIL 화면이 거의 비어 있습니다 — \(name)")
            }
        }

        model.section = .connect
        shoot("01-connect", size: CGSize(width: 1000, height: 760), view: AnyView(RootView(model: model).environment(\.snapshotRendering, true)))

        model.section = .pairing
        shoot("02-pairing", size: CGSize(width: 1000, height: 700), view: AnyView(RootView(model: model).environment(\.snapshotRendering, true)))

        model.section = .guide
        model.selectBrand(.samsung)
        shoot("03-guide", size: CGSize(width: 1000, height: 760), view: AnyView(RootView(model: model).environment(\.snapshotRendering, true)))
        shoot("03b-guide-full-samsung", size: CGSize(width: 1000, height: 2420), view: AnyView(RootView(model: model).environment(\.snapshotRendering, true)))

        model.selectBrand(.xiaomi)
        shoot("03c-guide-full-xiaomi", size: CGSize(width: 1000, height: 2420), view: AnyView(RootView(model: model).environment(\.snapshotRendering, true)))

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
