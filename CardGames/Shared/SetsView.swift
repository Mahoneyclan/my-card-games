// Sets of cards, one row each: the ones you're building, and both players' at the end. Shared by rummy games.
import SwiftUI

/// The sets you've made. Tap one to add lifted cards, or to take a card back out.
struct SetsView: View {
    let sets: [[Card]]
    let isAdding: Bool
    var drawn: Card?
    let tap: (Int, Card) -> Void
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your sets").font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
            if sets.isEmpty {
                Text("None yet. Tap three or more cards, then Make set.").font(.footnote)
            }
            // Two across on a sideways phone, so every set can be seen with your hand.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: isSideBySide ? 2 : 1), spacing: 8) {
                ForEach(sets.indices, id: \.self) { index in
                    SetRow(cards: sets[index]) { card in
                        Button { tap(index, card) } label: { CardView(card: card).newTag(card == drawn) }
                            .buttonStyle(CardButtonStyle())
                            .accessibilityLabel("\(card.name), in set \(index + 1)")
                            .accessibilityHint(isAdding ? "Adds the lifted cards to this set" : "Takes this card out of the set")
                    }
                }
            }
        }
        .frame(maxWidth: CardGrid.maxWidth, alignment: .leading)
    }
}

/// Cards laid face up when a hand ends: leftovers first, then the sets.
struct ShownHandView: View {
    let title: String
    let layout: MeldLayout
    /// Whose sets the extra cards were added to.
    var laidOffTitle = ""
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
            if !layout.deadwood.isEmpty {
                LazyVGrid(columns: isSideBySide ? CardGrid.compactColumns : CardGrid.columns, alignment: .leading, spacing: CardGrid.rowSpacing) {
                    ForEach(layout.deadwood, id: \.self) { CardView(card: $0) }
                }
            }
            ForEach(layout.melds, id: \.self) { SetRow(cards: $0) { CardView(card: $0) } }
            if !layout.laidOff.isEmpty {
                Text(laidOffTitle).font(.footnote)
                SetRow(cards: layout.laidOff) { CardView(card: $0) }
            }
        }
        .frame(maxWidth: CardGrid.maxWidth, alignment: .leading)
    }
}

private struct SetRow<Content: View>: View {
    let cards: [Card]
    @ViewBuilder let content: (Card) -> Content
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        LazyVGrid(columns: isSideBySide ? CardGrid.compactColumns : CardGrid.columns, alignment: .leading, spacing: CardGrid.rowSpacing) {
            ForEach(cards, id: \.self, content: content)
        }
        .padding(6)
        .background(.white.opacity(0.14), in: .rect(cornerRadius: 10))
    }
}
