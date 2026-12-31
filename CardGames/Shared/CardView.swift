// Draws one playing card, or the empty space for one. Shared by every game.
import SwiftUI

struct CardView: View {
    let card: Card

    var body: some View {
        GeometryReader { space in
            VStack(spacing: 0) {
                if let suit = card.suit {
                    Text(card.rank.label)
                        .font(.system(size: space.size.width * 0.5, weight: .bold, design: .rounded))
                    Image(systemName: suit.symbolName)
                        .font(.system(size: space.size.width * 0.42))
                } else {
                    Image(systemName: "star.fill")
                        .font(.system(size: space.size.width * 0.5))
                    Text(card.name)
                        .font(.system(size: space.size.width * 0.26, weight: .bold, design: .rounded))
                }
            }
            .foregroundStyle(card.suit?.colour ?? .purple) // The joker has no suit.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(CardView.shape, contentMode: .fit)
        .background(.white, in: .rect(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.black.opacity(0.35)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.name)
    }

    static let shape = 5.0 / 7.0
}

struct EmptyCardSpace: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .stroke(.white.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4]))
            .aspectRatio(CardView.shape, contentMode: .fit)
            .accessibilityHidden(true)
    }
}

extension Suit {
    var name: String { rawValue }

    var symbolName: String {
        switch self {
        case .clubs: "suit.club.fill"
        case .diamonds: "suit.diamond.fill"
        case .spades: "suit.spade.fill"
        case .hearts: "suit.heart.fill"
        }
    }

    var colour: Color {
        switch self {
        case .hearts, .diamonds: Color(red: 0.78, green: 0.05, blue: 0.1)
        case .clubs, .spades: .black
        }
    }
}

extension Rank {
    var label: String {
        switch self {
        case .jack: "J"
        case .queen: "Q"
        case .king: "K"
        case .ace: "A"
        case .joker: "Joker"
        default: String(rawValue)
        }
    }

    var name: String {
        switch self {
        case .jack: "Jack"
        case .queen: "Queen"
        case .king: "King"
        case .ace: "Ace"
        case .joker: "Joker"
        default: String(rawValue)
        }
    }
}

extension Card {
    var name: String { suit.map { "\(rank.name) of \($0.name)" } ?? rank.name }
}

extension Text {
    /// A few words under a card. Very large text shrinks to the card's column instead of breaking inside a word.
    func captionUnderCard() -> some View {
        font(.caption).lineLimit(1).minimumScaleFactor(0.5).fixedSize(horizontal: false, vertical: true).dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
