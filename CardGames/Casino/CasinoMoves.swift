// What a card can do in Casino: take cards, build, or be left on the table (rulebook pages 57–60).

extension Rank {
    /// Ace is 1 and numbers count themselves. Court cards have no value, so they can only be matched.
    var casinoValue: Int? { self == .ace ? 1 : rawValue <= 10 ? rawValue : nil }
}

/// Cards put together so that one card can take them all.
struct CasinoBuild: Codable, Hashable, Sendable {
    let value: Int
    /// Each group adds up to the value. More than one makes it a multiple build, whose value can't change.
    var groups: [[Card]]
    /// Whoever made it or last added to it.
    var owner: Int

    var cards: [Card] { groups.flatMap { $0 } }
}

/// One turn: a card from the hand and what it's used with.
struct CasinoMove: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case take, build(value: Int), leave }

    let card: Card
    let kind: Kind
    /// Loose cards on the table.
    var loose: Set<Card> = []
    /// Builds on the table, by their place in the list.
    var builds: Set<Int> = []
}

enum CasinoRules {
    static let highestBuild = 10

    /// Splits these numbers into groups that each add up to the value, using them all. Nil if it can't be done.
    static func groups<Item>(of items: [(item: Item, value: Int)], value: Int) -> [[Item]]? {
        let sorted = items.sorted { $0.value > $1.value }
        guard let first = sorted.first else { return [] }
        guard first.value <= value, items.reduce(0, { $0 + $1.value }).isMultiple(of: value) else { return nil }
        // The biggest must be in some group: try everything that could go with it.
        func fill(_ needed: Int, from start: Int, chosen: [Int]) -> [[Item]]? {
            if needed == 0 {
                let rest = sorted.indices.filter { !chosen.contains($0) }.map { sorted[$0] }
                return groups(of: rest, value: value).map { [chosen.map { sorted[$0].item }] + $0 }
            }
            for index in sorted.indices.dropFirst(start) where sorted[index].value <= needed {
                if let found = fill(needed - sorted[index].value, from: index + 1, chosen: chosen + [index]) { return found }
            }
            return nil
        }
        return fill(value - first.value, from: 1, chosen: [0])
    }

    /// Whether a card can take exactly these.
    static func canTake(_ card: Card, loose: Set<Card>, builds: [CasinoBuild]) -> Bool {
        guard !loose.isEmpty || !builds.isEmpty else { return false }
        guard let value = card.rank.casinoValue else {
            // A court card takes one that matches, or all three.
            return builds.isEmpty && loose.allSatisfy { $0.rank == card.rank } && (loose.count == 1 || loose.count == 3)
        }
        let values = loose.compactMap { item in item.rank.casinoValue.map { (item: item, value: $0) } }
        return values.count == loose.count && builds.allSatisfy { $0.value == value } && groups(of: values, value: value) != nil
    }

    /// The best a card can take: every matching build, and the loose cards worth the most together.
    static func bestTake(by card: Card, loose: [Card], builds: [CasinoBuild]) -> CasinoMove? {
        guard let value = card.rank.casinoValue else {
            let matching = loose.filter { $0.rank == card.rank }
            guard !matching.isEmpty else { return nil }
            return CasinoMove(card: card, kind: .take, loose: Set(matching.count == 3 ? matching : [bestCard(of: matching)]))
        }
        let taken = Set(builds.indices.filter { builds[$0].value == value })
        let best = bestGroups(loose, value: value)
        return best.isEmpty && taken.isEmpty ? nil : CasinoMove(card: card, kind: .take, loose: Set(best), builds: taken)
    }

    private static func bestCard(of cards: [Card]) -> Card { cards.max { worth($0) < worth($1) } ?? cards[0] }

    /// The most valuable set of loose cards that splits into groups adding up to the value.
    private static func bestGroups(_ loose: [Card], value: Int) -> [Card] {
        let usable = loose.filter { $0.rank.casinoValue.map { $0 <= value } ?? false }
        let options = sums(of: usable, value: value)
        func best(_ options: ArraySlice<[Card]>) -> [Card] {
            guard let first = options.first else { return [] }
            let without = best(options.dropFirst())
            let with = first + best(options.dropFirst().filter { Set($0).isDisjoint(with: first) }[...])
            return total(with) > total(without) ? with : without
        }
        // Only a very full table has more than this. Then the best single groups are chosen first.
        return best(options.sorted { total($0) > total($1) }.prefix(12))
    }

    /// Every group of these cards that adds up to the value.
    static func sums(of cards: [Card], value: Int) -> [[Card]] {
        guard value > 0, let first = cards.first else { return [] }
        let rest = Array(cards.dropFirst())
        let without = sums(of: rest, value: value)
        guard let own = first.rank.casinoValue, own <= value else { return without }
        return (own == value ? [[first]] : sums(of: rest, value: value - own).map { [first] + $0 }) + without
    }

    /// Roughly what a card is worth to capture: the point cards first, then spades, then any card.
    static func worth(_ card: Card) -> Double {
        var worth = 0.12 // Three points for most of the cards.
        if card.suit == .spades { worth += 0.15 }
        if card.rank == .ace { worth += 1 }
        if card == CasinoGame.bigCasino { worth += 2 }
        if card == CasinoGame.littleCasino { worth += 1 }
        return worth
    }

    static func total(_ cards: [Card]) -> Double { cards.reduce(0) { $0 + worth($1) } }
}
