import SwiftUI

private struct SnapshotRenderingKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// 창 없이 이미지로 그릴 때는 ScrollView 대신 같은 내용을 그대로 펼쳐 그린다.
    /// (오프스크린 캡처에서 스크롤 내용이 뒤집히거나 비는 문제를 피한다.)
    var snapshotRendering: Bool {
        get { self[SnapshotRenderingKey.self] }
        set { self[SnapshotRenderingKey.self] = newValue }
    }
}

/// 화면 본문의 공통 틀: 앱에서는 스크롤, 캡처에서는 고정 프레임.
struct PageScroll<Content: View>: View {
    @Environment(\.snapshotRendering) private var isSnapshot
    var spacing: CGFloat = 15
    @ViewBuilder var content: Content

    init(spacing: CGFloat = 15, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    private var body1: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        if isSnapshot {
            GeometryReader { proxy in
                body1
                    .padding(.horizontal, 24)
                    .padding(.top, 22)
                    .padding(.bottom, 26)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .clipped()
            }
            .background(Theme.canvas)
        } else {
            ScrollView {
                body1
                    .padding(.horizontal, 24)
                    .padding(.top, 22)
                    .padding(.bottom, 26)
            }
        }
    }
}
