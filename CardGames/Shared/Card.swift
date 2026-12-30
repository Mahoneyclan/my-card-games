// Playing cards and the standard 52-card deck, shared by every game.
import Foundation

/// Listed in the order a hand is laid out, so red and black suits alternate.
enum Suit: String, Codable, CaseIterable, Sendable {
    case clubs, diamonds, spades, hearts
}

/// Ace is high, as in the rulebook's "cards rank normally, ace high".
enum Rank: Int, Codable, CaseIterable, Comparable, Sendable {
    case two = 2, three, four, five, six, seven, eight, nine, ten, jack, queen, king, ace
    case joker

    static func < (lhs: Rank, rhs: Rank) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct Card: Codable, Hashable, Sendable {
    let rank: Rank
    /// Nil only for the joker.
    let suit: Suit?
    /// Tells identical cards apart in games with more than one pack. Nil in all the others.
    var copy: Int?

    static let joker = Card(rank: .joker, suit: nil)

    /// The 52 ordinary cards. Games that use the joker add it themselves.
    static let deck: [Card] = Suit.allCases.flatMap { suit in
        Rank.allCases.filter { $0 != .joker }.map { Card(rank: $0, suit: suit) }
    }
}

extension [Card] {
    /// Grouped by suit, low to high, with the joker last.
    var sortedForHand: [Card] {
        Suit.allCases.flatMap { suit in
            filter { $0.suit == suit }.sorted { $0.rank < $1.rank }
        } + filter { $0.suit == nil }
    }
}
