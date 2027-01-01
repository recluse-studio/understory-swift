// Fades the edge of something wide, so a person can tell there is more to scroll to.
import SwiftUI

struct SidewaysFade: ViewModifier {
    @State private var hasMore = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) {
                $0.contentSize.width - $0.visibleRect.maxX > 1
            } action: {
                hasMore = $1
            }
            .mask(alignment: .trailing) {
                HStack(spacing: 0) {
                    Color.black
                    LinearGradient(
                        colors: [.black, .black.opacity(hasMore ? 0 : 1)], startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: 36)
                }
            }
    }
}

extension View {
    func fadesWhereItScrolls() -> some View { modifier(SidewaysFade()) }
}
