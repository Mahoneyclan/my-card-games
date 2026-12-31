// The turned-up card with a few words about the hand. Under the players on a sideways phone, above your cards otherwise.
import SwiftUI

struct HandHeading: View {
    let card: Card?
    let title: String
    let lines: [String]
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        HStack(spacing: 12) {
            if let card {
                CardView(card: card).frame(width: isSideBySide ? 40 : 46).accessibilityLabel("Turned up: \(card.name)")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                ForEach(lines, id: \.self) { Text($0) }
            }
            .font(.subheadline)
        }
    }
}
