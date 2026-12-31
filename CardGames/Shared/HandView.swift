// A hand of cards to tap. Cards you can't use now are darker, and lifted ones stand up. Shared by every game.
import SwiftUI

struct HandView: View {
    let cards: [Card]
    let playable: Set<Card>
    /// Cards chosen so far, in games where you pick several before acting.
    var lifted: Set<Card> = []
    /// Cards just drawn or picked up, which get a "New" tag.
    var drawn: Set<Card> = []
    var name = "Your hand"
    let tap: (Card) -> Void
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        HandGrid(minimumWidth: isSideBySide ? 42 : 46, rowSpacing: isSideBySide ? 8 : CardGrid.rowSpacing) {
            ForEach(cards, id: \.self) { card in
                HandCard(card: card, isPlayable: playable.contains(card), isLifted: lifted.contains(card),
                         isNew: drawn.contains(card), tap: tap)
            }
        }
        .frame(maxWidth: CardGrid.maxWidth)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }
}

/// A hand in columns, one for each rank, so a big hand fits. For games where suits don't matter.
struct HandColumnsView: View {
    /// The cards of each rank together.
    let columns: [[Card]]
    var lifted: Set<Card> = []
    var drawn: Set<Card> = []
    let tap: (Card) -> Void

    @Environment(\.isSideBySide) private var isSideBySide
    /// How much of each covered card shows: its rank.
    private var step: Double { isSideBySide ? 24 : 30 }

    var body: some View {
        HandGrid(minimumWidth: isSideBySide ? 36 : 46, rowSpacing: isSideBySide ? 8 : CardGrid.rowSpacing) {
            ForEach(columns, id: \.self) { cards in
                ZStack(alignment: .top) {
                    ForEach(Array(cards.enumerated()), id: \.element) { index, card in
                        HandCard(card: card, isPlayable: true, isLifted: lifted.contains(card),
                                 isNew: drawn.contains(card), tap: tap)
                            .padding(.top, Double(index) * step)
                    }
                }
            }
        }
        .frame(maxWidth: CardGrid.maxWidth)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your hand")
    }
}

/// One card to tap in a hand.
private struct HandCard: View {
    let card: Card
    let isPlayable: Bool
    let isLifted: Bool
    let isNew: Bool
    let tap: (Card) -> Void

    var body: some View {
        Button { tap(card) } label: {
            CardView(card: card)
                .newTag(isNew)
                .overlay { if isLifted { RoundedRectangle(cornerRadius: 6).stroke(.yellow, lineWidth: 4) } }
                .offset(y: isLifted ? -8 : 0)
        }
        .buttonStyle(CardButtonStyle())
        .disabled(!isPlayable)
        .brightness(isPlayable ? 0 : -0.35) // Darker but still readable, for planning ahead.
        .accessibilityLabel(isNew ? "\(card.name), new" : card.name)
        .accessibilityAddTraits(isLifted ? .isSelected : [])
    }
}

extension View {
    /// A "New" tag across the top edge of a card.
    func newTag(_ isNew: Bool) -> some View {
        overlay(alignment: .top) {
            if isNew {
                Text("New")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 1)
                    .background(.blue, in: .capsule)
                    .overlay(Capsule().stroke(.white, lineWidth: 1.5))
                    .fixedSize()
                    .offset(y: -9)
            }
        }
    }
}

/// One card size for hands and sets, so they line up.
enum CardGrid {
    static let columns = [GridItem(.adaptive(minimum: 46, maximum: 76), spacing: 6)]
    /// For sets on a sideways phone: four across in half the width.
    static let compactColumns = [GridItem(.adaptive(minimum: 38, maximum: 46), spacing: 4)]
    static let rowSpacing = 12.0
    static let maxWidth = 700.0
}

/// The built-in styles fade disabled buttons, which makes the cards you can't play yet too faint to read.
struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 1.1 : 1)
    }
}
