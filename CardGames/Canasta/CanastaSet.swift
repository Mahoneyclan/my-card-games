// Canasta's cards, sets and points (rulebook pages 50–55): what makes a set, and what it's worth.
import Foundation

extension Card {
    /// Jokers and twos stand for any card.
    var isWild: Bool { rank == .joker || rank == .two }
    /// Bonus cards, laid down as soon as they turn up.
    var isRedThree: Bool { rank == .three && (suit == .hearts || suit == .diamonds) }
    var isBlackThree: Bool { rank == .three && !isRedThree }

    /// Table A on page 55. Red threes are counted separately.
    var canastaPoints: Int {
        switch rank {
        case .joker: 50
        case .two, .ace: 20
        case .eight, .nine, .ten, .jack, .queen, .king: 10
        case .three, .four, .five, .six, .seven: 5
        }
    }
}

extension [Card] {
    var canastaPoints: Int { reduce(0) { $0 + $1.canastaPoints } }

    /// By rank, ace high, with the wild cards last.
    var sortedForCanasta: [Card] {
        sorted { ($0.isWild ? 1 : 0, $0.rank, $0.name, $0.copy ?? 0) < ($1.isWild ? 1 : 0, $1.rank, $1.name, $1.copy ?? 0) }
    }
}

extension [Card] {
    /// The cards of each rank together, ace high, then twos and jokers.
    var columnsForCanasta: [[Card]] {
        sortedForCanasta.reduce(into: []) { columns, card in
            if columns.last?.last?.rank == card.rank { columns[columns.count - 1].append(card) } else { columns.append([card]) }
        }
    }
}

/// Three or more cards of one rank on the table, shared by two partners.
struct CanastaSet: Codable, Equatable, Sendable, Identifiable {
    static let canastaSize = 7
    static let maxWilds = 3

    let rank: Rank
    var cards: [Card]

    var id: Rank { rank }
    var wildCount: Int { cards.count { $0.isWild } }
    var naturalCount: Int { cards.count - wildCount }
    var isCanasta: Bool { cards.count >= Self.canastaSize }
    var isNatural: Bool { wildCount == 0 }
    var canastaBonus: Int { isCanasta ? (isNatural ? 500 : 300) : 0 }

    /// Why these cards can't be a set, in plain words, or nil if they can.
    var problem: String? {
        if cards.contains(where: { !$0.isWild && $0.rank != rank }) { return "A set is cards of one rank, plus wild cards" }
        if rank == .three, wildCount > 0 { return "Black 3s can't be mixed with wild cards" }
        if wildCount > Self.maxWilds { return "A set can hold three wild cards at most" }
        if cards.count < 3 { return "A set needs at least three cards" }
        if naturalCount < 2 { return "A set needs at least two cards that aren't wild" }
        return nil
    }
}

/// What one side scored in a hand.
struct CanastaSideScore: Codable, Equatable, Sendable {
    var cards = 0
    var canastas = 0
    var redThrees = 0
    var goingOut = 0
    /// Points lost for cards still held.
    var leftInHand = 0

    var total: Int { cards + canastas + redThrees + goingOut - leftInHand }

    init(sets: [CanastaSet], redThreeCount: Int, goingOut: Int, left: [Card]) {
        cards = sets.reduce(0) { $0 + $1.cards.canastaPoints }
        canastas = sets.reduce(0) { $0 + $1.canastaBonus }
        // All four count double. They count against a side that never laid a set.
        redThrees = redThreeCount * (redThreeCount == 4 ? 200 : 100) * (sets.isEmpty ? -1 : 1)
        self.goingOut = goingOut
        leftInHand = left.canastaPoints
    }
}
