// A row of overlapped cards that still shows every card's number. Shared by Cribbage and Casino.
import SwiftUI

struct OverlappedCards<Content: View>: View {
    let cards: [Card]
    /// Draws each card, so a game can move or label it.
    @ViewBuilder let content: (Card) -> Content

    var body: some View {
        HStack(spacing: -9) { // Only the empty edge of each card is covered.
            ForEach(cards, id: \.self) { content($0).frame(width: 38) }
        }
    }
}
