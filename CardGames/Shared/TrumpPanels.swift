// Choices, headings and prompts for trick-taking games, mostly those with trumps.
import SwiftUI

/// The four suits in a row, for naming trumps or a joker.
struct SuitChoices: View {
    let suits: [Suit]
    /// What tapping a suit does, for VoiceOver.
    let label: (Suit) -> String
    let choose: (Suit) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Suit.allCases, id: \.self) { suit in
                Button { choose(suit) } label: { Image(systemName: suit.symbolName).foregroundStyle(suit.colour) }
                    .buttonStyle(ChoiceStyle(isChosen: false))
                    .disabled(!suits.contains(suit))
                    .accessibilityLabel(label(suit))
            }
        }
        .frame(maxWidth: 340)
    }
}

/// Who chose trumps, and the tricks each side has won once play begins.
struct ContractLine: View {
    let contract: String
    let tricks: [Int]?

    var body: some View {
        VStack(spacing: 2) {
            Text(contract).bold()
            if let tricks {
                Text(Seats.sideNames.indices.map { "\(Seats.sideNames[$0]): \(tricks[$0])" }.joined(separator: "   "))
            }
        }
        .font(.subheadline)
    }
}

extension Trick {
    /// What to tell the person when it's their turn, in games without bowers.
    func prompt(legalCards: [Card]) -> String {
        guard let suit = ledSuit else { return "Your turn: lead any card" }
        let canFollow = legalCards.contains { $0.suit == suit }
        return canFollow ? "Your turn: follow \(suit.name)" : "Your turn: no \(suit.name), play any card"
    }
}

extension TrumpTrick {
    /// What to tell the person when it's their turn.
    func prompt(legalCards: [Card]) -> String {
        guard let suit = ledSuit else { return "Your turn: lead any card" }
        let canFollow = legalCards.contains { self.suit(of: $0) == suit }
        return canFollow ? "Your turn: follow \(suit.name)" : "Your turn: no \(suit.name), play any card"
    }
}

/// A choice on the table. The chosen one has the same yellow edge as a lifted card.
struct ChoiceStyle: ButtonStyle {
    let isChosen: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.bold())
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(.black)
            .background(.white.opacity(configuration.isPressed ? 0.7 : 1), in: .rect(cornerRadius: 8))
            .overlay { if isChosen { RoundedRectangle(cornerRadius: 8).stroke(.yellow, lineWidth: 4) } }
            .opacity(isEnabled ? 1 : 0.45)
            .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
