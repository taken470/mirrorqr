import Foundation

/// `최근 기록` 을 클립보드로 내보낼 때의 글.
public enum LogExport {
    /// 기록 전체를 **최신 줄이 맨 위**에 오도록 뒤집어 한 덩어리로 만든다.
    ///
    /// 앱은 시간 순(오래된 것이 위)으로 쌓아 두므로, 오류를 붙여 넣어 볼 때는
    /// 방금 난 오류가 먼저 보이도록 순서를 뒤집는다.
    public static func newestFirst(_ lines: [String]) -> String {
        lines.reversed().joined(separator: "\n")
    }
}
