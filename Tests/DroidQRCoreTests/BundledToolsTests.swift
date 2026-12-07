import XCTest
@testable import DroidQRCore

/// 앱 번들 안 도구 경로 규칙.
final class BundledToolsTests: XCTestCase {
    func testDirectoryFromAppExecutable() {
        XCTAssertEqual(
            BundledTools.directory(forExecutableAt: "/Applications/DroidQR.app/Contents/MacOS/DroidQR"),
            "/Applications/DroidQR.app/Contents/Resources/tools"
        )
        XCTAssertEqual(
            BundledTools.directory(forExecutableAt: "/Users/me/Downloads/DroidQR.app/Contents/MacOS/DroidQR"),
            "/Users/me/Downloads/DroidQR.app/Contents/Resources/tools"
        )
        // .app 번들이 아니면 nil
        XCTAssertNil(BundledTools.directory(forExecutableAt: "/usr/local/bin/DroidQR"))
        XCTAssertNil(BundledTools.directory(forExecutableAt: ".build/debug/DroidQR"))
        XCTAssertNil(BundledTools.directory(forExecutableAt: ""))
    }

    func testCandidatesPreferHostArch() {
        let directory = "/Applications/DroidQR.app/Contents/Resources/tools"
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
        let directory = "/Applications/DroidQR.app/Contents/Resources/tools"
        XCTAssertEqual(BundledTools.serverPath(in: directory), "\(directory)/scrcpy-server")
        XCTAssertEqual(BundledTools.licensesPath(in: directory), "\(directory)/LICENSES.txt")
    }

    func testUsableRequiresBothTools() {
        let directory = "/tools"
        let present: Set<String> = ["/tools/adb", "/tools/scrcpy"]
        XCTAssertTrue(BundledTools.isUsable(directory: directory) { present.contains($0) })
        XCTAssertFalse(BundledTools.isUsable(directory: directory) { $0 == "/tools/adb" })
        XCTAssertFalse(BundledTools.isUsable(directory: "") { _ in true })
    }
}
