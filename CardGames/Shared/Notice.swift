// A plain-language problem message with the technical detail tucked behind "Details". Shared by every game.
import SwiftUI

struct Notice: Equatable {
    let message: String
    let details: String
}

struct NoticeBanner: View {
    @Binding var notice: Notice?

    var body: some View {
        if let notice {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Label(notice.message, systemImage: "exclamationmark.triangle")
                    Spacer()
                    Button("Dismiss", systemImage: "xmark") { self.notice = nil }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                }
                DisclosureGroup("Details") {
                    Text(verbatim: notice.details).font(.footnote).textSelection(.enabled)
                }
            }
            .padding()
            .background(.background, in: .rect(cornerRadius: 12))
            .foregroundStyle(Color.primary) // Not `.primary`: that would inherit the table's white.
        }
    }
}
