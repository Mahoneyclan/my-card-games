// Groups and runs ("melds") for the rummy family: finding the best way to arrange a hand.
import Foundation

extension Rank {
    /// Rummy counts the ace low: 1 up to king 13.
    var lowOrder: Int { self == .ace ? 1 : rawValue }
    /// What a leftover card costs: face cards 10, others their face value.
    var deadwoodValue: Int { min(lowOrder, 10) }
}

extension [Card] {
    var deadwoodValue: Int { reduce(0) { $0 + $1.rank.deadwoodValue } }
    var sortedLow: [Card] { sorted { ($0.rank.lowOrder, $0.name) < ($1.rank.lowOrder, $1.name) } }
    /// Three or four of one rank.
    var isGroup: Bool { count >= 3 && Set(map(\.rank)).count == 1 }
    /// Three or more of one suit in a row.
    var isRun: Bool {
        let orders = map(\.rank.lowOrder).sorted()
        return count >= 3 && Set(map(\.suit)).count == 1 && zip(orders, orders.dropFirst()).allSatisfy { $1 == $0 + 1 }
    }
    var isMeld: Bool { isGroup || isRun }
}

/// A hand arranged into melds and leftovers.
struct MeldLayout: Codable, Equatable, Sendable {
    var melds: [[Card]] = []
    var deadwood: [Card]
    /// Cards added to the other player's melds.
    var laidOff: [Card] = []

    var deadwoodValue: Int { deadwood.deadwoodValue }
    var isGin: Bool { deadwood.isEmpty }
    var allCards: [Card] { melds.flatMap { $0 } + laidOff + deadwood }
}

enum MeldFinder {
    /// The arrangement with the least deadwood. If `others` is given, leftovers may be laid off onto those melds.
    static func best(_ hand: [Card], layingOffOnto others: [[Card]] = []) -> MeldLayout {
        let cards = hand.sortedLow
        let melds = allMelds(in: cards)
        var best = layOff(MeldLayout(deadwood: cards), onto: others)

        // Tries every set of melds that don't share a card. A hand holds three at most, so this stays small.
        func search(from start: Int, chosen: [[Card]], left: [Card]) {
            for index in melds.indices.dropFirst(start) where melds[index].allSatisfy(left.contains) {
                let rest = left.filter { !melds[index].contains($0) }
                let picked = chosen + [melds[index]]
                let layout = layOff(MeldLayout(melds: picked, deadwood: rest), onto: others)
                if layout.deadwoodValue < best.deadwoodValue { best = layout }
                search(from: index + 1, chosen: picked, left: rest)
            }
        }
        search(from: 0, chosen: [], left: cards)
        return best
    }

    /// The hand in the melds the player chose. If `others` is given, leftovers are laid off onto those melds.
    static func arrange(_ hand: [Card], melds: [[Card]], layingOffOnto others: [[Card]] = []) -> MeldLayout {
        let melded = Set(melds.flatMap { $0 })
        return layOff(MeldLayout(melds: melds, deadwood: hand.filter { !melded.contains($0) }.sortedLow), onto: others)
    }

    static func allMelds(in cards: [Card]) -> [[Card]] {
        var melds: [[Card]] = []
        for rank in Rank.allCases {
            let same = cards.filter { $0.rank == rank }
            if same.count >= 3 { melds.append(same) }
            if same.count == 4 { melds += same.map { left in same.filter { $0 != left } } }
        }
        for suit in Suit.allCases {
            let suited = cards.filter { $0.suit == suit }.sortedLow
            for start in suited.indices {
                var run = [suited[start]]
                for card in suited.dropFirst(start + 1) {
                    guard let last = run.last, card.rank.lowOrder == last.rank.lowOrder + 1 else { break }
                    run.append(card)
                    if run.count >= 3 { melds.append(run) }
                }
            }
        }
        return melds
    }

    private static func layOff(_ layout: MeldLayout, onto others: [[Card]]) -> MeldLayout {
        var layout = layout
        // Runs first: a card added to a run can make room for another, but one added to a group can't.
        for meld in others.filter({ !$0.isGroup }) + others.filter(\.isGroup) {
            var meld = meld
            while let card = layout.deadwood.first(where: { extends(meld, $0) }) {
                layout.deadwood.removeAll { $0 == card }
                layout.laidOff.append(card)
                meld = (meld + [card]).sortedLow
            }
        }
        return layout
    }

    private static func extends(_ meld: [Card], _ card: Card) -> Bool {
        guard let first = meld.first, let last = meld.last else { return false }
        if meld.isGroup { return card.rank == first.rank }
        return card.suit == first.suit
            && (card.rank.lowOrder == first.rank.lowOrder - 1 || card.rank.lowOrder == last.rank.lowOrder + 1)
    }
}
