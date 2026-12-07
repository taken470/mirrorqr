import XCTest
@testable import MirrorQRCore

/// 앱 번들 안 도구 경로 규칙.
final class BundledToolsTests: XCTestCase {
    func testDirectoryFromAppExecutable() {
        XCTAssertEqual(
            BundledTools.directory(forExecutableAt: "/Applications/MirrorQR.app/Contents/MacOS/MirrorQR"),
            "/Applications/MirrorQR.app/Contents/Resources/tools"
        )
        XCTAssertEqual(
            BundledTools.directory(forExecutableAt: "/Users/me/Downloads/MirrorQR.app/Contents/MacOS/MirrorQR"),
            "/Users/me/Downloads/MirrorQR.app/Contents/Resources/tools"
        )
        // .app 번들이 아니면 nil
        XCTAssertNil(BundledTools.directory(forExecutableAt: "/usr/local/bin/MirrorQR"))
        XCTAssertNil(BundledTools.directory(forExecutableAt: ".build/debug/MirrorQR"))
        XCTAssertNil(BundledTools.directory(forExecutableAt: ""))
    }

    func testCandidatesPreferHostArch() {
        let directory = "/Applications/MirrorQR.app/Contents/Resources/tools"
        let adb = BundledTools.candidates(named: "adb", in: directory)
        let scrcpy = BundledTools.candidates(named: "scrcpy", in: directory)
        XCTAssertEqual(adb.first, "\(directory)/adb", "adb 는 겸용 fat 이라 이름 그대로가 1순위")
        XCTAssertEqual(scrcpy.last, "\(directory)/scrcpy")
        #if arch(arm64)
        XCTAssertEqual(scrcpy.first, "\(directory)/scrcpy-arm64")
        #elseif arch(x86_64)
        XCTAssertEqual(scrcpy.first, "\(directory)/scrcpy-x86_64")
        #endif
        XCTAssertEqual(Set(adb).count, adb.count)
    }

    func testServerAndLicensesPaths() {
        let directory = "/Applications/MirrorQR.app/Contents/Resources/tools"
        XCTAssertEqual(BundledTools.serverPath(in: directory), "\(directory)/scrcpy-server")
        XCTAssertEqual(BundledTools.licensesPath(in: directory), "\(directory)/LICENSES.txt")
    }

    func testIconDirectory() {
        let directory = "/Applications/MirrorQR.app/Contents/Resources/tools"
        let icons = BundledTools.iconDirectory(in: directory)
        XCTAssertEqual(icons, "\(directory)/icons")

        // 창 아이콘이 실제로 있을 때만 SCRCPY_ICON_DIR 로 넘긴다.
        XCTAssertEqual(
            BundledTools.iconDirectory(in: directory) { $0 == "\(icons)/scrcpy.png" },
            icons
        )
        XCTAssertNil(BundledTools.iconDirectory(in: directory) { _ in false })
        XCTAssertNil(BundledTools.iconDirectory(in: "") { _ in true })

        XCTAssertEqual(BundledTools.windowIconName, "scrcpy.png")
        XCTAssertEqual(BundledTools.disconnectedIconName, "disconnected.png")
    }

    func testNoticeDocumentsCoverEveryReferencedFile() {
        let directory = "/Applications/MirrorQR.app/Contents/Resources/tools"
        // LICENSES.txt 가 가리키는 문서는 모두 목록에 있어야 한다.
        for expected in [
            "LICENSES.txt",
            "LICENSE-scrcpy.txt",
            "NOTICE-adb.txt",
            "LICENSE-LGPL-2.1.txt",
            "LICENSE-dav1d.txt",
            "LICENSE-SDL3.txt",
            "LICENSE-zlib.txt",
            "SOURCES.txt"
        ] {
            XCTAssertTrue(
                BundledTools.noticeDocumentNames.contains(expected),
                "빠진 고지 문서: \(expected)"
            )
        }
        XCTAssertEqual(
            Set(BundledTools.noticeDocumentNames).count,
            BundledTools.noticeDocumentNames.count,
            "중복된 이름이 있습니다"
        )

        // 실제로 있는 문서만, 목록 순서대로 돌려준다.
        let present: Set<String> = [
            "\(directory)/LICENSES.txt",
            "\(directory)/SOURCES.txt",
            "\(directory)/adb"
        ]
        XCTAssertEqual(
            BundledTools.noticeDocuments(in: directory) { present.contains($0) },
            ["\(directory)/LICENSES.txt", "\(directory)/SOURCES.txt"]
        )
        XCTAssertTrue(BundledTools.noticeDocuments(in: directory) { _ in false }.isEmpty)
    }

    func testUsableRequiresBothTools() {
        let directory = "/tools"
        let present: Set<String> = ["/tools/adb", "/tools/scrcpy"]
        XCTAssertTrue(BundledTools.isUsable(directory: directory) { present.contains($0) })
        XCTAssertFalse(BundledTools.isUsable(directory: directory) { $0 == "/tools/adb" })
        XCTAssertFalse(BundledTools.isUsable(directory: "") { _ in true })
    }
}
