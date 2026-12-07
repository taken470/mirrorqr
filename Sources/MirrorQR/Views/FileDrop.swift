import AppKit
import Foundation
import UniformTypeIdentifiers

/// 파일 드롭을 앱 어디서나 같은 방식으로 받기 위한 도우미.
///
/// macOS SwiftUI 드롭에서 실제로 막히던 지점이 셋이었다.
///  1. `.onDrop(of: [UTType.fileURL])` 만 걸면 Finder 가 보내는 다른 표현(`public.url`,
///     파일 표현)을 놓치는 경우가 있다. → `public.file-url` 과 `public.url` 을 모두 받는다.
///  2. 드롭을 받는 뷰가 `Button` 이면 클릭 대상이 먼저 가로채 드롭이 닿지 않는다.
///     → 드롭존은 버튼 대신 탭 제스처로 바꿔 두었다(`FileDropZone`).
///  3. `loadItem(public.file-url)` 은 소스에 따라 `Data`·`URL`·`NSURL`·문자열로 온다.
///     → 세 표현을 모두 읽고, 그래도 안 되면 파일 표현을 임시로 복사해 받는다.
enum FileDrop {
    /// 드롭으로 받을 종류 — 파일·폴더 주소(fileURL)와 일반 URL.
    static let types: [UTType] = [.fileURL, .url]

    /// 마지막 수단으로 복사해 둔 드롭 파일의 뿌리 (보낸 뒤 지운다).
    static var temporaryRoot: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("MirrorQR-drops", isDirectory: true)
    }

    /// 떨어진 항목들을 파일 주소로 바꾼다. 결과는 메인 큐에서 한 번에 돌려준다.
    static func collect(_ providers: [NSItemProvider], completion: @escaping ([URL]) -> Void) {
        guard !providers.isEmpty else {
            completion([])
            return
        }
        let collected = DroppedURLs()
        let group = DispatchGroup()
        for provider in providers {
            group.enter()
            load(from: provider) { url in
                if let url { collected.append(url) }
                group.leave()
            }
        }
        group.notify(queue: .main) { completion(collected.all) }
    }

    /// ① `loadObject(ofClass: URL.self)` → ② `loadItem(public.file-url)` → ③ 파일 표현 복사.
    private static func load(from provider: NSItemProvider, completion: @escaping (URL?) -> Void) {
        guard provider.canLoadObject(ofClass: URL.self) else {
            loadFileURLItem(from: provider, completion: completion)
            return
        }
        _ = provider.loadObject(ofClass: URL.self) { object, _ in
            if let url = object {
                completion(url)
            } else {
                loadFileURLItem(from: provider, completion: completion)
            }
        }
    }

    private static func loadFileURLItem(from provider: NSItemProvider, completion: @escaping (URL?) -> Void) {
        guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else {
            loadFileRepresentation(from: provider, completion: completion)
            return
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            if let url = fileURL(from: item) {
                completion(url)
            } else {
                loadFileRepresentation(from: provider, completion: completion)
            }
        }
    }

    /// `loadItem` 이 주는 여러 표현을 파일 주소로 읽는다.
    private static func fileURL(from item: NSSecureCoding?) -> URL? {
        switch item {
        case let url as URL:
            return url
        case let url as NSURL:
            return url as URL
        case let data as Data:
            return URL(dataRepresentation: data, relativeTo: nil)
        case let text as String:
            return URL(string: text)
        default:
            return nil
        }
    }

    /// 마지막 수단 — 파일 표현을 받아 임시 폴더로 복사한다.
    /// (복사본은 전송이 끝난 뒤 `removeTemporaryCopy(for:)` 로 지운다.)
    private static func loadFileRepresentation(from provider: NSItemProvider, completion: @escaping (URL?) -> Void) {
        let identifier = provider.registeredTypeIdentifiers
            .first { UTType($0)?.conforms(to: .data) == true }
            ?? UTType.data.identifier
        _ = provider.loadFileRepresentation(forTypeIdentifier: identifier) { url, _ in
            guard let url else {
                completion(nil)
                return
            }
            let folder = temporaryRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let copy = folder.appendingPathComponent(url.lastPathComponent)
                try FileManager.default.copyItem(at: url, to: copy)
                completion(copy)
            } catch {
                completion(nil)
            }
        }
    }

    /// 드롭 때문에 만든 임시 복사본이면 그 폴더째 지운다.
    static func removeTemporaryCopy(for url: URL) {
        let root = temporaryRoot.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        guard path.hasPrefix(root + "/") else { return }
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    static func discardTemporaryCopies(in urls: [URL]) {
        for url in urls { removeTemporaryCopy(for: url) }
    }
}
