import Foundation

/// H.265 로 시작한 scrcpy 가 기기·맥 쪽 인코더/디코더 문제로 곧바로 끝났을 때,
/// 같은 설정으로 H.264 재시도를 할지 판단한다.
///
/// 근거 (scrcpy 5.0.1 실제 소스·바이너리)
/// - 기기에 HEVC 인코더가 없으면 scrcpy-server 가
///   `[server] ERROR: Could not create default video encoder for h265` 를 남기고 끝난다.
///   (server/.../video/SurfaceEncoder.java `createMediaCodec`)
/// - 맥에서 HEVC 디코더를 열지 못하면 scrcpy 가
///   `ERROR: Decoder 'h265': no decoder for h265` / `could not open codec` 을 남긴다.
/// - 정상 실행 중에도 `Using video encoder: '…hevc.encoder'` 처럼 h265/hevc 이름이 나오므로,
///   이름만으로는 판단하지 않고 **실패 문구 + h265/hevc 언급**이 함께 있을 때만 폴백한다.
public enum VideoCodecFallback {
    /// 이번 실행이 H.265 였는지 확인하는 표시.
    static let codecNames = ["h265", "hevc"]

    /// 인코더·디코더를 만들지 못했을 때 scrcpy 가 남기는 문구.
    static let failurePhrases = [
        "could not create default video encoder",
        "could not create video encoder",
        "unknown encoder",
        "incorrect encoder type",
        "no decoder for",
        "could not open codec"
    ]

    /// `log` (이번 실행에서 새로 붙은 scrcpy 로그) 를 보고 H.264 재시도가 필요한지.
    public static func shouldFallBack(toH264 log: String) -> Bool {
        let lower = log.lowercased()
        guard codecNames.contains(where: { lower.contains($0) }) else { return false }
        if failurePhrases.contains(where: { lower.contains($0) }) { return true }
        // `Video encoder '…' for h265 not found`
        return lower.contains("encoder") && lower.contains("not found")
    }

    /// 화면과 기록에 남길 한 줄. (영어/한국어)
    public static func notice(codec: VideoCodec) -> String {
        L10n.t(
            "This phone can't encode \(codec.displayName) — switched to H.264 automatically",
            "이 폰은 \(codec.displayName) 인코더를 만들지 못해 H.264로 자동 전환했습니다"
        )
    }
}
