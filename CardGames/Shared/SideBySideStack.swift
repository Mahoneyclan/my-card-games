// One thing above another, or beside it on a sideways phone, where there's little height to spare.
import SwiftUI

struct SideBySideStack<Content: View>: View {
    var spacing = 16.0
    @ViewBuilder let content: Content
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        let layout = isSideBySide ? AnyLayout(HStackLayout(alignment: .top, spacing: 12)) : AnyLayout(VStackLayout(spacing: spacing))
        layout { content }
    }
}
