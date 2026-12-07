import Foundation

/// 맥에서 폰으로 보내는 파일 한 개의 상태.
public struct TransferItem: Identifiable, Equatable {
    public enum State: String, Equatable {
        case waiting
        case sending
        case sent
        case failed

        /// 보내기가 끝난 상태인지 (성공이든 실패든).
        public var isSettled: Bool { self == .sent || self == .failed }
    }

    public let id: Int
    public let name: String
    public let byteSize: Int64
    public var state: State

    public init(id: Int, name: String, byteSize: Int64, state: State = .waiting) {
        self.id = id
        self.name = name
        self.byteSize = byteSize
        self.state = state
    }

    /// 화면에 쓰는 크기 문구 (`12.3 MB`).
    public var byteText: String { FileTransfer.byteText(byteSize) }
}

/// 드롭존 카드 안에서 보여 주는 전송 진행 상황.
///
/// 파일 목록과 각 파일의 상태만 들고 있고, 화면에 필요한 숫자·문구는 여기서 만든다.
/// (`adb push` 는 진행률 콜백을 주지 않으므로 진행률은 **끝난 파일 수 / 전체 파일 수** 로 센다.)
public struct TransferProgress: Equatable {
    public private(set) var items: [TransferItem]
    public let destination: String

    public init(items: [TransferItem], destination: String = FileTransfer.remoteDirectory) {
        self.items = items
        self.destination = destination
    }

    /// 파일 이름·크기 목록으로 대기 상태의 진행 상황을 만든다.
    public static func make(
        files: [(name: String, byteSize: Int64)],
        destination: String = FileTransfer.remoteDirectory
    ) -> TransferProgress {
        let items = files.enumerated().map { index, file in
            TransferItem(id: index, name: file.name, byteSize: file.byteSize)
        }
        return TransferProgress(items: items, destination: destination)
    }

    // MARK: 숫자

    public var total: Int { items.count }
    public var sentCount: Int { items.filter { $0.state == .sent }.count }
    public var failedCount: Int { items.filter { $0.state == .failed }.count }
    public var settledCount: Int { items.filter { $0.state.isSettled }.count }

    public var totalBytes: Int64 { items.reduce(0) { $0 + $1.byteSize } }
    public var sentBytes: Int64 {
        items.filter { $0.state == .sent }.reduce(0) { $0 + $1.byteSize }
    }

    /// 0…1 사이 진행률 (끝난 파일 수 기준).
    public var fraction: Double {
        guard total > 0 else { return 0 }
        return Double(settledCount) / Double(total)
    }

    public var isActive: Bool { items.contains { $0.state == .sending } }
    public var isFinished: Bool { total > 0 && settledCount == total }
    public var isAllSent: Bool { isFinished && failedCount == 0 }

    public var currentItem: TransferItem? { items.first { $0.state == .sending } }

    /// 지금 보내는 순번 (1부터). 다 끝났으면 전체 개수.
    public var currentNumber: Int {
        if let index = items.firstIndex(where: { $0.state == .sending }) { return index + 1 }
        return max(settledCount, items.isEmpty ? 0 : 1)
    }

    /// `2 / 5`
    public var counterText: String { "\(currentNumber) / \(total)" }
    public var totalByteText: String { FileTransfer.byteText(totalBytes) }

    /// 카드 위쪽에 한 줄로 쓰는 상태 문구.
    public var summary: String {
        if isAllSent {
            return L10n.count(
                total,
                one: "Sent 1 file to the phone",
                many: "Sent \(total) files to the phone",
                korean: "파일 \(total)개를 폰으로 보냈습니다"
            )
        }
        if isFinished {
            return L10n.t(
                "\(sentCount) sent · \(failedCount) failed",
                "\(sentCount)개 전송 · \(failedCount)개 실패"
            )
        }
        if isActive {
            return L10n.t(
                "Sending \(currentNumber) of \(total)…",
                "\(total)개 중 \(currentNumber)번째를 보내는 중…"
            )
        }
        return L10n.t(
            "Waiting to send \(total) file(s)",
            "\(total)개 파일을 보낼 준비"
        )
    }

    // MARK: 상태 바꾸기

    public mutating func markSending(_ index: Int) {
        guard items.indices.contains(index) else { return }
        items[index].state = .sending
    }

    public mutating func markSent(_ index: Int) {
        guard items.indices.contains(index) else { return }
        items[index].state = .sent
    }

    public mutating func markFailed(_ index: Int) {
        guard items.indices.contains(index) else { return }
        items[index].state = .failed
    }
}
