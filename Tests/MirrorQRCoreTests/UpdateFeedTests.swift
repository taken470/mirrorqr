import XCTest
@testable import MirrorQRCore

final class UpdateFeedTests: XCTestCase {
    private let sample = """
    {
      "version": "1.2.2",
      "build": "6",
      "url": "https://github.com/taken470/droidqr/releases/download/v1.2.2/MirrorQR-v1.2.2.zip",
      "sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
      "notes": "앱 안에서 바로 업데이트\\n· 메뉴와 사이드바에 「업데이트 확인…」",
      "release_url": "https://github.com/taken470/droidqr/releases/tag/v1.2.2"
    }
    """.data(using: .utf8)!

    func testParsesControlJSON() throws {
        let feed = try UpdateFeed(data: sample)
        XCTAssertEqual(feed.version, "1.2.2")
        XCTAssertEqual(feed.build, "6")
        XCTAssertEqual(feed.sha256.count, 64)
        XCTAssertEqual(feed.zip?.lastPathComponent, "MirrorQR-v1.2.2.zip")
        XCTAssertEqual(feed.release?.lastPathComponent, "v1.2.2")
        XCTAssertTrue(feed.notes.contains("업데이트"))
        XCTAssertTrue(feed.isUsable)
    }

    func testAcceptsNumericBuildAndMissingOptionalFields() throws {
        let minimal = """
        {"version":"1.3.0","build":7,"url":"https://example.com/MirrorQR-v1.3.0.zip",
         "sha256":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}
        """.data(using: .utf8)!
        let feed = try UpdateFeed(data: minimal)
        XCTAssertEqual(feed.build, "7")
        XCTAssertEqual(feed.notes, "")
        XCTAssertEqual(feed.releaseURL, "")
        XCTAssertNil(feed.release)
    }

    func testRejectsBrokenControlJSON() {
        XCTAssertThrowsError(try UpdateFeed(data: Data("{".utf8)))
        XCTAssertThrowsError(try UpdateFeed(data: Data("[]".utf8)))

        let missingVersion = """
        {"url":"https://example.com/a.zip","sha256":"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"}
        """.data(using: .utf8)!
        XCTAssertThrowsError(try UpdateFeed(data: missingVersion))

        let shortHash = """
        {"version":"1.2.2","url":"https://example.com/a.zip","sha256":"abc"}
        """.data(using: .utf8)!
        XCTAssertThrowsError(try UpdateFeed(data: shortHash))

        let notHTTPS = """
        {"version":"1.2.2","url":"http://example.com/a.zip",
         "sha256":"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"}
        """.data(using: .utf8)!
        XCTAssertThrowsError(try UpdateFeed(data: notHTTPS))
    }

    func testVersionComparison() {
        XCTAssertEqual(UpdateVersion.compare("1.2.1", "1.2.2"), .orderedAscending)
        XCTAssertTrue(UpdateVersion.isNewer("1.2.2", than: "1.2.1"))
        XCTAssertFalse(UpdateVersion.isNewer("1.2.1", than: "1.2.1"))
        XCTAssertFalse(UpdateVersion.isNewer("1.2.1", than: "1.2.2"))
        XCTAssertTrue(UpdateVersion.isNewer("v1.10.0", than: "1.9.9"))
        XCTAssertTrue(UpdateVersion.isNewer("1.2", than: "1.1.9"))
        XCTAssertEqual(UpdateVersion.compare("v1.2.2", "1.2.2"), .orderedSame)
        XCTAssertTrue(UpdateVersion.isNewer("2.0", than: "1.99.99"))
    }

    func testBuildNumberDecidesWhenVersionsMatch() throws {
        var feed = try UpdateFeed(data: sample)
        XCTAssertFalse(feed.isNewer(than: RunningVersion(version: "1.2.2", build: "6")))
        XCTAssertTrue(feed.isNewer(than: RunningVersion(version: "1.2.2", build: "5")))
        XCTAssertFalse(feed.isNewer(than: RunningVersion(version: "1.2.3", build: "1")))
        XCTAssertTrue(feed.isNewer(than: RunningVersion(version: "1.2.1", build: "5")))

        feed.build = ""
        XCTAssertFalse(feed.isNewer(than: RunningVersion(version: "1.2.2", build: "6")))
    }

    func testSHA256DigestAndMismatch() throws {
        // 알려진 값 — sha256("hello")
        XCTAssertEqual(
            UpdateDigest.sha256(of: Data("hello".utf8)),
            "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"
        )
        XCTAssertEqual(
            UpdateDigest.sha256(of: Data()),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        )

        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("mirrorqr-digest-\(UUID().uuidString).zip")
        try Data("hello".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        XCTAssertTrue(try UpdateDigest.matches(
            file,
            expected: "2CF24DBA5FB0A30E26E83B2AC5B9E29E1B161E5C1FA7425E73043362938B9824"
        ))
        XCTAssertFalse(try UpdateDigest.matches(file, expected: String(repeating: "0", count: 64)))
        XCTAssertFalse(try UpdateDigest.matches(file, expected: "abc"))

        XCTAssertTrue(UpdateDigest.isSHA256Hex(String(repeating: "f", count: 64)))
        XCTAssertFalse(UpdateDigest.isSHA256Hex(String(repeating: "z", count: 64)))
        XCTAssertFalse(UpdateDigest.isSHA256Hex(String(repeating: "f", count: 63)))
    }

    func testFeedAddresses() {
        XCTAssertEqual(UpdateChannel.controlURLs.count, 2)
        XCTAssertEqual(
            UpdateChannel.controlURLs.first,
            "https://raw.githubusercontent.com/taken470/mirrorqr/main/control.json"
        )
        XCTAssertEqual(
            UpdateChannel.controlURLs.last,
            "https://raw.githubusercontent.com/taken470/droidqr/main/control.json"
        )
        for address in UpdateChannel.controlURLs {
            XCTAssertTrue(address.hasPrefix("https://"))
            XCTAssertEqual(URL(string: address)?.lastPathComponent, "control.json")
        }
    }
}
