import AppKit
import MirrorQRCore

/// 앱 안에서 스스로 업데이트한다.
///
/// 공개 저장소의 `control.json` 을 읽어 새 버전이 있으면 알리고,
/// `.zip` 을 내려받아 sha256 으로 검증한 뒤 압축을 풀어 지금 실행 중인
/// `MirrorQR.app` 을 바꾸고 스스로 새 버전으로 다시 열린다.
/// (TalkTab 의 `Updater` 와 같은 구조를 MirrorQR 에 맞춰 옮긴 구현)
final class Updater {
    static let shared = Updater()

    private var busy = false
    /// 마지막으로 읽은 배포 피드 (진단·자체 점검용).
    private(set) var latestFeed: UpdateFeed?

    private enum Keys {
        static let lastCheck = "mirrorqr.lastUpdateCheckAt"
    }

    private var defaults: UserDefaults { .standard }

    private var runningVersion: RunningVersion {
        RunningVersion(version: MirrorQRVersion.version, build: MirrorQRVersion.build)
    }

    // MARK: - 확인

    /// 앱을 켤 때 하루 한 번만, 조용히 살펴본다. 실패·비공개 저장소는 그냥 넘어간다.
    func autoCheckIfDue() {
        let last = defaults.object(forKey: Keys.lastCheck) as? Date ?? .distantPast
        guard Date().timeIntervalSince(last) >= 24 * 60 * 60 else { return }
        checkForUpdates(interactive: false)
    }

    /// `interactive` 면 결과를 창으로 알리고, 아니면(자동 확인) 조용히 넘어간다.
    func checkForUpdates(interactive: Bool) {
        guard !busy else { return }
        busy = true

        fetchFeed(urls: UpdateChannel.controlURLs) { [weak self] result in
            guard let self else { return }
            self.busy = false
            // 자동 확인이 24시간에 한 번만 돌도록, 성공·실패와 상관없이 시각을 남긴다.
            self.defaults.set(Date(), forKey: Keys.lastCheck)

            switch result {
            case .success(let feed):
                self.latestFeed = feed
                if feed.isNewer(than: self.runningVersion) {
                    self.offer(feed)
                } else if interactive {
                    self.alert(
                        title: L10n.t("You're up to date", "최신 버전입니다"),
                        message: L10n.t(
                            "MirrorQR v\(self.runningVersion.version) (build \(self.runningVersion.build)) is the newest version.",
                            "지금 쓰고 계신 MirrorQR v\(self.runningVersion.version) (빌드 \(self.runningVersion.build))이 가장 새 버전입니다."
                        )
                    )
                }
            case .failure(let failure):
                guard interactive else { return }
                self.report(failure)
            }
        }
    }

    private enum CheckFailure: Error {
        /// 404 · 비공개 저장소 · 공개 릴리스 전 — 새 버전이 없거나 피드를 아직 읽을 수 없다.
        case unavailable
        /// 인터넷 문제.
        case unreachable(String)
        /// 응답은 왔지만 `control.json` 형식이 아니다.
        case unreadable
    }

    /// 주소를 차례로 시도한다 — 저장소 이름이 바뀌어도 옛 주소·새 주소 중 하나는 통한다.
    private func fetchFeed(urls: [String], completion: @escaping (Result<UpdateFeed, CheckFailure>) -> Void) {
        guard !urls.isEmpty else {
            DispatchQueue.main.async { completion(.failure(.unavailable)) }
            return
        }
        guard let url = URL(string: urls[0]) else {
            fetchFeed(urls: Array(urls.dropFirst()), completion: completion)
            return
        }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20
        request.setValue("MirrorQR/\(MirrorQRVersion.version)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if error == nil, status == 200, let data, let feed = try? UpdateFeed(data: data) {
                DispatchQueue.main.async { completion(.success(feed)) }
                return
            }

            // 옛 주소가 404 거나 연결이 안 되면 새 주소로 한 번 더.
            let rest = Array(urls.dropFirst())
            if !rest.isEmpty {
                self?.fetchFeed(urls: rest, completion: completion)
                return
            }

            let failure: CheckFailure
            if let error, status != 200 {
                failure = .unreachable(error.localizedDescription)
            } else if status != 200 {
                failure = .unavailable
            } else {
                failure = .unreadable
            }
            DispatchQueue.main.async { completion(.failure(failure)) }
        }.resume()
    }

    // MARK: - 안내

    private func report(_ failure: CheckFailure) {
        switch failure {
        case .unavailable:
            alert(
                title: L10n.t(
                    "No update available right now",
                    "지금은 최신 버전이거나 비공개 저장소 상태입니다"
                ),
                message: L10n.t(
                    "The update feed (control.json) is not public yet, so there is nothing to install. " +
                        "When a new version is published here, MirrorQR will offer it.",
                    "업데이트 피드(control.json)가 아직 공개되어 있지 않아 받을 것이 없습니다. " +
                        "새 버전이 공개되면 이 자리에서 바로 안내하고 설치합니다."
                )
            )
        case .unreachable(let detail):
            alert(
                title: L10n.t("Couldn't check for updates", "업데이트를 확인하지 못했습니다"),
                message: L10n.t(
                    "Check your internet connection and try again.\n\(detail)",
                    "인터넷 연결을 확인한 뒤 다시 시도해 주세요.\n\(detail)"
                )
            )
        case .unreadable:
            alert(
                title: L10n.t("Couldn't read the update information", "업데이트 정보를 읽지 못했습니다"),
                message: L10n.t(
                    "The control.json on the release server could not be read.",
                    "배포 서버의 control.json 형식을 확인해 주세요."
                )
            )
        }
    }

    private func offer(_ feed: UpdateFeed) {
        let alert = NSAlert()
        alert.messageText = L10n.t(
            "MirrorQR v\(feed.version) is available",
            "MirrorQR v\(feed.version)이 나왔습니다"
        )
        alert.informativeText = L10n.t(
            "You are using v\(runningVersion.version) (build \(runningVersion.build)).\n\n",
            "지금 쓰고 계신 버전은 v\(runningVersion.version) (빌드 \(runningVersion.build))입니다.\n\n"
        ) + summary(feed.notes)
        alert.alertStyle = .informational
        alert.addButton(withTitle: L10n.t("Update Now", "지금 업데이트"))
        alert.addButton(withTitle: L10n.t("Later", "나중에"))
        if feed.release != nil {
            alert.addButton(withTitle: L10n.t("Release page", "릴리스 페이지"))
        }
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            startUpdate(feed)
        } else if response == .alertThirdButtonReturn, let release = feed.release {
            NSWorkspace.shared.open(release)
        }
    }

    private func summary(_ notes: String) -> String {
        let lines = notes
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let picked = Array(lines.prefix(8))
        var text = picked.joined(separator: "\n")
        if lines.count > 8 { text += "\n…" }
        if text.count > 800 { text = String(text.prefix(800)) + "…" }
        return text
    }

    // MARK: - 내려받기 · 설치

    func startUpdate(_ feed: UpdateFeed) {
        guard !busy else { return }
        guard let zipURL = feed.zip, zipURL.scheme?.lowercased() == "https" else {
            alert(
                title: L10n.t("The update address is not valid", "업데이트 주소가 올바르지 않습니다"),
                message: L10n.t(
                    "Please download the new version from the release page.",
                    "릴리스 페이지에서 새 버전을 내려받아 주세요."
                ),
                release: feed.release
            )
            return
        }

        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension == "app" else {
            alert(
                title: L10n.t("Can't update this build", "업데이트할 수 없습니다"),
                message: L10n.t(
                    "Automatic updates only work in the released app.\nPlease download the new version from the release page.",
                    "개발용 빌드에서는 자동 업데이트를 쓸 수 없습니다.\n릴리스 페이지에서 새 버전을 내려받아 주세요."
                ),
                release: feed.release
            )
            return
        }
        let parent = appURL.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parent.path) else {
            alert(
                title: L10n.t("Can't write to the Applications folder", "앱 폴더에 쓸 수 없습니다"),
                message: L10n.t(
                    "\(parent.path) is not writable.\nMove MirrorQR.app to Applications or download the new version from the release page.",
                    "\(parent.path)에 쓰기 권한이 없습니다.\nMirrorQR.app 을 「응용 프로그램」으로 옮기거나 릴리스 페이지에서 직접 설치해 주세요."
                ),
                release: feed.release
            )
            return
        }

        busy = true
        let progress = UpdateProgressPanel(
            message: L10n.t(
                "Downloading MirrorQR v\(feed.version)…",
                "MirrorQR v\(feed.version) 내려받는 중…"
            )
        )
        progress.show()

        URLSession.shared.downloadTask(with: zipURL) { [weak self] temporaryURL, _, error in
            guard let self else { return }
            guard let temporaryURL else {
                DispatchQueue.main.async {
                    progress.dismiss()
                    self.busy = false
                    self.alert(
                        title: L10n.t("Couldn't download the update", "내려받지 못했습니다"),
                        message: error?.localizedDescription
                            ?? L10n.t("No response from the network.", "네트워크 응답이 없습니다."),
                        release: feed.release
                    )
                }
                return
            }

            let workDirectory = FileManager.default.temporaryDirectory
                .appendingPathComponent("MirrorQRUpdate-\(UUID().uuidString)", isDirectory: true)

            do {
                try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
                let zipFile = workDirectory.appendingPathComponent("update.zip")
                try FileManager.default.moveItem(at: temporaryURL, to: zipFile)

                DispatchQueue.main.async {
                    progress.update(L10n.t("Checking the download…", "내려받은 파일 확인 중…"))
                }
                let verified = try UpdateDigest.matches(zipFile, expected: feed.sha256)
                guard verified else { throw UpdateError.hashMismatch }

                DispatchQueue.main.async {
                    progress.update(L10n.t("Unpacking…", "압축 푸는 중…"))
                }
                let unzipped = workDirectory.appendingPathComponent("unzipped", isDirectory: true)
                try FileManager.default.createDirectory(at: unzipped, withIntermediateDirectories: true)
                try Updater.unzip(zipFile, to: unzipped)

                guard let newApp = Updater.firstApp(in: unzipped) else {
                    throw UpdateError.noAppBundle
                }
                guard newApp.lastPathComponent.lowercased() == "\(MirrorQRVersion.appName).app".lowercased() else {
                    throw UpdateError.noAppBundle
                }

                DispatchQueue.main.async {
                    progress.update(L10n.t(
                        "Installing… the app will reopen in a moment.",
                        "설치 중… 잠시 뒤 앱이 다시 열립니다."
                    ))
                    self.install(newApp: newApp, over: appURL, progress: progress, feed: feed)
                }
            } catch {
                try? FileManager.default.removeItem(at: workDirectory)
                DispatchQueue.main.async {
                    progress.dismiss()
                    self.busy = false
                    let reason: String
                    if let updateError = error as? UpdateError {
                        switch updateError {
                        case .hashMismatch:
                            reason = L10n.t(
                                "The downloaded file's checksum (sha256) does not match the published value.\n" +
                                    "Please download the new version from the release page.",
                                "내려받은 파일의 검증값(sha256)이 배포 정보와 다릅니다.\n" +
                                    "릴리스 페이지에서 직접 내려받아 주세요."
                            )
                        case .unzipFailed:
                            reason = L10n.t("The archive could not be unpacked.", "압축을 풀지 못했습니다.")
                        case .noAppBundle:
                            reason = L10n.t(
                                "MirrorQR.app was not found inside the archive.",
                                "압축 안에서 MirrorQR.app 을 찾지 못했습니다."
                            )
                        }
                    } else {
                        reason = error.localizedDescription
                    }
                    self.alert(
                        title: L10n.t("The update could not be installed", "업데이트하지 못했습니다"),
                        message: reason,
                        release: feed.release
                    )
                }
            }
        }.resume()
    }

    /// `/tmp` 의 도우미 스크립트가 이 앱이 끝나기를 기다렸다가 번들을 바꾸고 새 버전을 연다.
    private func install(newApp: URL, over destination: URL, progress: UpdateProgressPanel, feed: UpdateFeed) {
        let scriptDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MirrorQRUpdater-\(UUID().uuidString)", isDirectory: true)
        let script = scriptDirectory.appendingPathComponent("update.sh")

        let body = """
        #!/bin/sh
        # MirrorQR 자동 업데이트 도우미 — 실행 중인 앱이 끝나면 번들을 바꾸고 다시 연다.
        PID="$1"
        SRC="$2"
        DEST="$3"
        BACKUP="${DEST}.old"
        /bin/rm -rf "$BACKUP"
        while /bin/kill -0 "$PID" 2>/dev/null; do /bin/sleep 0.2; done
        if [ -e "$DEST" ]; then /bin/mv "$DEST" "$BACKUP" || exit 1; fi
        if /usr/bin/ditto "$SRC" "$DEST"; then
          /bin/rm -rf "$BACKUP"
          /usr/bin/xattr -dr com.apple.quarantine "$DEST" >/dev/null 2>&1
          /usr/bin/open -n "$DEST"
        else
          /bin/rm -rf "$DEST"
          if [ -e "$BACKUP" ]; then /bin/mv "$BACKUP" "$DEST"; fi
          exit 1
        fi
        """

        do {
            try FileManager.default.createDirectory(at: scriptDirectory, withIntermediateDirectories: true)
            try body.write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)

            let launcher = Process()
            launcher.executableURL = URL(fileURLWithPath: "/bin/sh")
            launcher.arguments = [
                "-c",
                "nohup /bin/sh '\(script.path)' \(ProcessInfo.processInfo.processIdentifier) " +
                    "'\(newApp.path)' '\(destination.path)' >/tmp/mirrorqr-update.log 2>&1 &"
            ]
            try launcher.run()
        } catch {
            progress.dismiss()
            busy = false
            alert(
                title: L10n.t("Couldn't start the installer", "설치 도우미를 시작하지 못했습니다"),
                message: error.localizedDescription,
                release: feed.release
            )
            return
        }

        progress.dismiss()
        busy = false
        NSApp.terminate(nil)
    }

    // MARK: - 도구

    enum UpdateError: Error {
        case hashMismatch
        case unzipFailed
        case noAppBundle
    }

    static func unzip(_ zip: URL, to directory: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", zip.path, directory.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw UpdateError.unzipFailed }
    }

    static func firstApp(in directory: URL) -> URL? {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return contents.first { $0.pathExtension.lowercased() == "app" }
    }

    private func alert(title: String, message: String, release: URL? = nil) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: L10n.t("OK", "확인"))
        if release != nil { alert.addButton(withTitle: L10n.t("Open release page", "릴리스 페이지 열기")) }
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertSecondButtonReturn, let release {
            NSWorkspace.shared.open(release)
        }
    }
}

/// 업데이트를 내려받는 동안 보여 주는 작은 진행 창.
final class UpdateProgressPanel: NSPanel {
    private let label = NSTextField(labelWithString: "")
    private let spinner = NSProgressIndicator()

    init(message: String) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 96),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        title = L10n.t("MirrorQR update", "MirrorQR 업데이트")
        isReleasedWhenClosed = false
        level = .floating
        animationBehavior = .none

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 96))
        contentView = content

        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.frame = NSRect(x: 20, y: 37, width: 16, height: 16)
        spinner.startAnimation(nil)
        content.addSubview(spinner)

        label.stringValue = message
        label.font = NSFont.systemFont(ofSize: 13)
        label.lineBreakMode = .byTruncatingTail
        label.frame = NSRect(x: 50, y: 38, width: 330, height: 20)
        content.addSubview(label)
    }

    func show() {
        center()
        NSApp.activate(ignoringOtherApps: true)
        orderFrontRegardless()
    }

    func update(_ text: String) {
        label.stringValue = text
    }

    func dismiss() {
        spinner.stopAnimation(nil)
        orderOut(nil)
    }
}
