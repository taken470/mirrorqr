import Foundation

/// `adb start-server` 를 돌린 뒤 `최근 기록` 에 한 줄을 남길지 정한다.
///
/// adb 서버가 이미 떠 있으면 `adb start-server` 는 아무것도 출력하지 않는다. 그런데 예전에는
/// 그 빈 출력으로도 `adb start-server — ` 를 남겨, 15초마다 도는 배경 점검이 기록 창을
/// 빈 줄로 채웠다. 그 탓에 진짜 `adb pair` 오류가 화면 밖으로 밀려났다.
public enum AdbServerNote {
    /// start-server 출력에서 남길 첫 줄 (앞뒤 공백 제거).
    public static func firstLine(of output: String) -> String {
        output
            .split(whereSeparator: { $0.isNewline })
            .first
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    }

    /// 이번 확인 결과를 기록에 남길지.
    ///
    /// - 사용자가 직접 누른 확인(정리·미러링 시작)이면 남긴다.
    /// - 서버 충돌을 찾았으면 남긴다.
    /// - 그 밖에는 adb 가 실제로 무언가를 출력했을 때만 남긴다 (데몬을 새로 띄운 경우 등).
    public static func shouldRecord(output: String, conflict: AdbConflict, explicit: Bool) -> Bool {
        if explicit { return true }
        if conflict.isDetected { return true }
        return !firstLine(of: output).isEmpty
    }
}
