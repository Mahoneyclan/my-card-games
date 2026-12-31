// The stock (face down) and discard pile (face up), side by side. Tap one to draw. Shared by every drawing game.
import SwiftUI

struct PilesView: View {
    let stockCount: Int
    let topDiscard: Card?
    var discardTitle = "Discards"
    var takeHint = "Takes the top card"
    let canDraw: Bool
    let canTake: Bool
    let draw: () -> Void
    let take: () -> Void
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            pile("Stock: \(stockCount)", isEnabled: canDraw, action: draw) { CardBack() }
                .accessibilityLabel("Stock, \(stockCount) cards")
                .accessibilityHint("Draws the top card")
            pile(discardTitle, isEnabled: canTake, action: take) {
                if let topDiscard { CardView(card: topDiscard) } else { EmptyCardSpace() }
            }
            .accessibilityLabel(topDiscard.map { "\(discardTitle), \($0.name) on top" } ?? "Discards, empty")
            .accessibilityHint(takeHint)
        }
    }

    private func pile(_ title: String, isEnabled: Bool, action: @escaping () -> Void,
                      @ViewBuilder card: () -> some View) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                card()
                    .frame(width: isSideBySide ? 58 : 72)
                    .padding(4)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white, lineWidth: isEnabled ? 3 : 0))
                Text(title).font(.caption).underline(isEnabled).fixedSize()
            }
        }
        .buttonStyle(CardButtonStyle())
        .disabled(!isEnabled)
    }
}

struct CardBack: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Color(red: 0.12, green: 0.22, blue: 0.5))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.7), lineWidth: 2).padding(5))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.7)))
            .aspectRatio(CardView.shape, contentMode: .fit)
            .accessibilityHidden(true)
    }
}
