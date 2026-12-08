import AppKit
import SwiftUI
import MirrorQRCore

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

/// 앱 화면을 `--render-shots <폴더>` 로 저장한다.
///
/// 영어·한국어를 모두 그려 `en/` · `ko/` 폴더에 넣는다 (시스템 언어에 따라 자동 전환되는지
/// 눈으로 확인하기 위해서다). 입력기 경고·scrcpy 경고·adb 충돌 화면도 함께 그린다.
@MainActor
enum Reporter {
    static func renderShots(to directory: String) -> Int32 {
        let root = URL(fileURLWithPath: directory)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let originalLanguage = L10n.language
        defer { L10n.setLanguage(originalLanguage) }

        var failures: [String] = []

        func shoot(_ name: String, size: CGSize, into folder: URL, view: AnyView) {
            let results = Snapshot.candidates(of: view, size: size)
            guard !results.isEmpty else {
                failures.append("\(folder.lastPathComponent)/\(name)")
                print("FAIL 이미지를 만들지 못했습니다 — \(name)")
                return
            }
            let primary = results.first(where: { $0.name == "hosting" && $0.colors >= 60 })
                ?? results.max(by: { $0.colors < $1.colors })!

            guard let data = Snapshot.pngData(primary.image) else {
                failures.append("\(folder.lastPathComponent)/\(name)")
                print("FAIL PNG 로 바꾸지 못했습니다 — \(name)")
                return
            }
            do {
                try data.write(to: folder.appendingPathComponent("\(name).png"))
            } catch {
                failures.append("\(folder.lastPathComponent)/\(name)")
                print("FAIL 저장하지 못했습니다 — \(name): \(error.localizedDescription)")
                return
            }
            print("INFO \(folder.lastPathComponent)/\(name).png \(Int(size.width))×\(Int(size.height))pt · \(primary.name) · 고유색 \(primary.colors)")
            if primary.colors < 60 {
                failures.append("\(folder.lastPathComponent)/\(name)")
                print("FAIL 화면이 거의 비어 있습니다 — \(name)")
            }
        }

        func shootQR(_ model: AppModel, into folder: URL) {
            guard let qr = model.qrImage, let data = Snapshot.pngData(qr) else {
                failures.append("\(folder.lastPathComponent)/04-qr")
                print("FAIL QR 이미지를 만들지 못했습니다")
                return
            }
            try? data.write(to: folder.appendingPathComponent("04-qr.png"))
            print("INFO \(folder.lastPathComponent)/04-qr.png \(Int(qr.size.width))×\(Int(qr.size.height))px · payload \(model.qrPayload)")
        }

        for language in AppLanguage.allCases {
            L10n.setLanguage(language)
            let folder = root.appendingPathComponent(language.rawValue, isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            let model = AppModel(preview: true)
            model.section = .connect
            shoot(
                "01-connect",
                size: CGSize(width: 1000, height: 1060),
                into: folder,
                view: AnyView(RootView(model: model).environment(\.snapshotRendering, true))
            )

            model.section = .pairing
            shoot(
                "02-pairing",
                size: CGSize(width: 1000, height: 900),
                into: folder,
                view: AnyView(RootView(model: model).environment(\.snapshotRendering, true))
            )

            // 08 — 드롭존에서 파일을 보내는 중인 모습 (파일명·순번·진행률·저장 경로)
            let transferModel = AppModel(preview: true)
            var transferProgress = TransferProgress.make(files: [
                (name: "IMG_20261208_091512.jpg", byteSize: 4_812_004),
                (name: "clip_gimpo_4k.mp4", byteSize: 48_120_400),
                (name: "여권사진_보정본.png", byteSize: 2_204_112),
                (name: "계약서_12월.pdf", byteSize: 214_552)
            ])
            transferProgress.markSending(0)
            transferProgress.markSent(0)
            transferProgress.markSending(1)
            transferModel.previewTransfer(transferProgress)
            transferModel.section = .connect
            shoot(
                "08-transfer",
                size: CGSize(width: 1000, height: 1060),
                into: folder,
                view: AnyView(RootView(model: transferModel).environment(\.snapshotRendering, true))
            )

            model.section = .guide
            model.selectBrand(.samsung)
            shoot(
                "03-guide",
                size: CGSize(width: 1000, height: 900),
                into: folder,
                view: AnyView(RootView(model: model).environment(\.snapshotRendering, true))
            )
            shoot(
                "03b-guide-full-samsung",
                size: CGSize(width: 1000, height: 2900),
                into: folder,
                view: AnyView(RootView(model: model).environment(\.snapshotRendering, true))
            )

            model.selectBrand(.xiaomi)
            shoot(
                "03c-guide-full-xiaomi",
                size: CGSize(width: 1000, height: 2900),
                into: folder,
                view: AnyView(RootView(model: model).environment(\.snapshotRendering, true))
            )

            shootQR(model, into: folder)

            // 05 — 맥 입력기가 한글일 때의 경고 배너
            let warningModel = AppModel(preview: true)
            warningModel.previewInputSource(InputSourceState(
                id: "com.apple.inputmethod.Korean.2SetKorean",
                name: L10n.t("Korean (2-set)", "두벌식"),
                isASCIICapable: false
            ))
            warningModel.section = .connect
            shoot(
                "05-input-warning",
                size: CGSize(width: 1000, height: 1060),
                into: folder,
                view: AnyView(RootView(model: warningModel).environment(\.snapshotRendering, true))
            )

            // 06 — scrcpy 가 남긴 경고·오류가 화면에 뜬 모습
            let issueModel = AppModel(preview: true)
            issueModel.previewScrcpyHighlights([
                ScrcpyLog.Entry(severity: .warn, text: "WARN: Could not open audio device"),
                ScrcpyLog.Entry(severity: .error, text: "ERROR: Could not start video stream")
            ])
            issueModel.section = .connect
            shoot(
                "06-scrcpy-warnings",
                size: CGSize(width: 1000, height: 1200),
                into: folder,
                view: AnyView(RootView(model: issueModel).environment(\.snapshotRendering, true))
            )

            // 07 — 다른 adb 와 충돌한 모습
            let conflictModel = AppModel(preview: true)
            conflictModel.previewAdbConflict(
                AdbConflict(evidence: ["adb server version (41) doesn't match this client (39); killing..."]),
                foreign: ["  1234 /opt/homebrew/bin/adb -L tcp:5037 fork-server server"]
            )
            conflictModel.section = .connect
            shoot(
                "07-adb-conflict",
                size: CGSize(width: 1000, height: 1060),
                into: folder,
                view: AnyView(RootView(model: conflictModel).environment(\.snapshotRendering, true))
            )

            // 09 — 샤오미·포코: 입력 주입(INJECT_EVENTS) 차단을 감지한 배너
            let blockedModel = AppModel(preview: true)
            blockedModel.previewScrcpyHighlights([
                ScrcpyLog.Entry(
                    severity: .error,
                    text: "Caused by: java.lang.SecurityException: Injecting input events requires the caller (or the source of the instrumentation, if any) to have the INJECT_EVENTS permission."
                )
            ])
            blockedModel.section = .connect
            shoot(
                "09-inject-events",
                size: CGSize(width: 1000, height: 1180),
                into: folder,
                view: AnyView(RootView(model: blockedModel).environment(\.snapshotRendering, true))
            )

            // 10 — 처음 설정 안의 자주 묻는 질문(제조사별 설정·증상별 해결)
            shoot(
                "10-guide-faq",
                size: CGSize(width: 900, height: 1500),
                into: folder,
                view: AnyView(
                    VStack(alignment: .leading, spacing: 0) { FAQCard() }
                        .padding(24)
                        .background(Theme.canvas)
                )
            )
        }

        print(failures.isEmpty ? "SHOTS OK" : "SHOTS FAILED (\(failures.count))")
        return failures.isEmpty ? 0 : 1
    }
}
