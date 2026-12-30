// Trumps, and how the cards rank once they are known. Shared by games with bowers: Five Hundred and Euchre.

/// What trumps can be, in the order Five Hundred ranks them, lowest first. Raw values are used in saved games, so they must never change.
enum Strain: String, Codable, CaseIterable, Sendable {
    case spades, clubs, diamonds, hearts, noTrumps

    var suit: Suit? {
        switch self {
        case .spades: .spades
        case .clubs: .clubs
        case .diamonds: .diamonds
        case .hearts: .hearts
        case .noTrumps: nil
        }
    }

    init(_ suit: Suit) {
        switch suit {
        case .spades: self = .spades
        case .clubs: self = .clubs
        case .diamonds: self = .diamonds
        case .hearts: self = .hearts
        }
    }

    /// The suit a card counts as: the left bower and the joker belong to trumps. Nil for the joker in no trumps.
    func suit(of card: Card) -> Suit? {
        card == .joker || isLeftBower(card) ? suit : card.suit
    }

    /// Higher beats lower within a suit. Trumps run joker, right bower, left bower, ace and down.
    func strength(of card: Card) -> Int {
        if card == .joker { return 30 }
        if card.rank == .jack, let suit, card.suit == suit { return 20 }
        return isLeftBower(card) ? 19 : card.rank.rawValue
    }

    /// The other jack of the trump colour.
    private func isLeftBower(_ card: Card) -> Bool {
        card.rank == .jack && card.suit != nil && card.suit == suit?.sameColour
    }
}

extension Suit {
    var sameColour: Suit {
        switch self {
        case .clubs: .spades
        case .spades: .clubs
        case .diamonds: .hearts
        case .hearts: .diamonds
        }
    }
}

extension Strain {
    var name: String { suit?.name ?? "no trumps" }
    /// The plain-text suit symbol, never the emoji.
    var symbol: String {
        switch self {
        case .spades: "♠\u{FE0E}"
        case .clubs: "♣\u{FE0E}"
        case .diamonds: "♦\u{FE0E}"
        case .hearts: "♥\u{FE0E}"
        case .noTrumps: "NT"
        }
    }
}
