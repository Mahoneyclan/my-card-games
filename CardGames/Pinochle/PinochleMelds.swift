// Melds in Pinochle, what they're worth, and which ones a player may claim (rulebook pages 117–119).

/// Raw values are used in saved games, so they must never change.
enum PinochleMeldKind: String, Codable, CaseIterable, Sendable {
    case sequence, royalMarriage = "royal-marriage", marriage, pinochle, aces, kings, queens, jacks

    enum Group { case suits, pinochle, fours }

    /// The book's classes A, B and C.
    var group: Group {
        switch self {
        case .sequence, .royalMarriage, .marriage: .suits
        case .pinochle: .pinochle
        case .aces, .kings, .queens, .jacks: .fours
        }
    }

    var points: Int {
        switch self {
        case .sequence: 150
        case .aces: 100
        case .kings: 80
        case .queens: 60
        case .royalMarriage, .pinochle, .jacks: 40
        case .marriage: 20
        }
    }

    /// The cards it's made of, once for each suit it could be in. The pack's two copies of a card are the same here.
    func patterns(trumps: Suit) -> [[Card]] {
        func cards(_ ranks: [Rank], _ suit: Suit) -> [Card] { ranks.map { Card(rank: $0, suit: suit) } }
        func four(_ rank: Rank) -> [[Card]] { [Suit.allCases.map { Card(rank: rank, suit: $0) }] }
        switch self {
        case .sequence: return [cards([.ace, .ten, .king, .queen, .jack], trumps)]
        case .royalMarriage: return [cards([.king, .queen], trumps)]
        case .marriage: return Suit.allCases.filter { $0 != trumps }.map { cards([.king, .queen], $0) }
        case .pinochle: return [[Card(rank: .queen, suit: .spades), Card(rank: .jack, suit: .diamonds)]]
        case .aces: return four(.ace)
        case .kings: return four(.king)
        case .queens: return four(.queen)
        case .jacks: return four(.jack)
        }
    }
}

struct PinochleMeld: Codable, Hashable, Sendable {
    let kind: PinochleMeldKind
    let cards: [Card]
}

enum PinochleMelds {
    /// Every kind and suit of meld that can be claimed now, best first, using cards already on the table where allowed.
    static func available(hand: [Card], claimed: [PinochleMeld], trumps: Suit) -> [PinochleMeld] {
        PinochleMeldKind.allCases.flatMap { kind in
            kind.patterns(trumps: trumps).compactMap { best(kind, pattern: $0, hand: hand, claimed: claimed) }
        }.sorted { $0.kind.points > $1.kind.points }
    }

    /// A card may be used again in another class, or in a higher meld of the same class, but every new meld needs at
    /// least one card that isn't on the table yet.
    private static func best(_ kind: PinochleMeldKind, pattern: [Card], hand: [Card], claimed: [PinochleMeld]) -> PinochleMeld? {
        let onTable = Set(claimed.flatMap(\.cards))
        func mayUse(_ card: Card) -> Bool {
            claimed.allSatisfy { !$0.cards.contains(card) || $0.kind.group != kind.group || $0.kind.points < kind.points }
        }
        let copies = pattern.map { wanted in hand.filter { $0.rank == wanted.rank && $0.suit == wanted.suit && mayUse($0) } }
        guard copies.allSatisfy({ !$0.isEmpty }) else { return nil }
        // Prefer cards on the table, to keep fresh ones for later.
        var cards = copies.compactMap { choices in choices.first(where: onTable.contains) ?? choices.first }
        if cards.allSatisfy(onTable.contains) {
            guard let index = copies.firstIndex(where: { $0.contains { !onTable.contains($0) } }),
                  let fresh = copies[index].first(where: { !onTable.contains($0) }) else { return nil }
            cards[index] = fresh
        }
        return PinochleMeld(kind: kind, cards: cards)
    }
}

extension Rank {
    /// Ace, ten, king, queen, jack, nine: the ten is second highest.
    var pinochleStrength: Int {
        switch self {
        case .ace: 6
        case .ten: 5
        case .king: 4
        case .queen: 3
        case .jack: 2
        default: 1
        }
    }

    /// What a card is worth to whoever wins it in a trick.
    var pinochlePoints: Int {
        switch self {
        case .ace: 11
        case .ten: 10
        case .king: 4
        case .queen: 3
        case .jack: 2
        default: 0
        }
    }
}

extension [Card] {
    /// By suit, trumps last, each low to high the way Pinochle ranks them.
    func sortedForPinochle(trumps: Suit?) -> [Card] {
        let suits = Suit.allCases.filter { $0 != trumps } + [trumps].compactMap { $0 }
        return suits.flatMap { suit in
            filter { $0.suit == suit }.sorted { ($0.rank.pinochleStrength, $0.copy ?? 0) < ($1.rank.pinochleStrength, $1.copy ?? 0) }
        }
    }
}
