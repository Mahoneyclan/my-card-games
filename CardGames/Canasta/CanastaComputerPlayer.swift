// How the computer plays Canasta. It sees only what a person in its seat could: its own hand, the sets on the
// table, the discards and how many cards everyone holds.
import Foundation

struct CanastaTurnView {
    let hand: [Card]
    let mySets: [CanastaSet]
    let theirSets: [CanastaSet]
    let discards: [Card]
    let hasOpened: Bool
    /// Points my side's first sets still need.
    let needed: Int
    let isFrozen: Bool
}

extension CanastaGame {
    var turnView: CanastaTurnView {
        CanastaTurnView(hand: hands[turn], mySets: sets[side], theirSets: sets[1 - side], discards: discards,
                        hasOpened: hasOpened[side], needed: opening.map { max(0, $0.needed - $0.points) } ?? 0,
                        isFrozen: isFrozen)
    }
}

enum CanastaComputerPlayer {
    struct Lay: Equatable {
        let cards: [Card]
        let rank: Rank
    }

    // MARK: Taking the pile

    /// How to take the discards, if it's possible and worth it: cards to lay first, then those to use with the top card.
    static func pilePlan(_ view: CanastaTurnView, ways: [[Card]]) -> (first: [Lay], using: [Card])? {
        guard let top = view.discards.last else { return nil }
        for way in ways {
            // Not worth a wild card for a small pile.
            if view.discards.count < 4, way.contains(where: \.isWild) || top.isWild { continue }
            guard !view.hasOpened else { return ([], way) }
            let points = (way + [top]).canastaPoints
            let rest = view.hand.filter { !way.contains($0) && $0.rank != way.first?.rank }
            if points >= view.needed { return ([], way) }
            if let lays = openingLays(rest, needed: view.needed - points) { return (lays, way) }
        }
        return nil
    }

    // MARK: Laying sets

    /// Everything to lay this turn. Empty when there's nothing worth laying.
    static func lays(_ view: CanastaTurnView) -> [Lay] {
        if let all = goingOutLays(view) { return all }
        let lays: [Lay]
        if view.hasOpened {
            lays = usefulLays(view)
        } else {
            guard let opening = openingLays(view.hand, needed: view.needed) else { return [] }
            lays = opening
        }
        return keepingEnough(lays, view)
    }

    /// The first sets, using as few wild cards as will reach the minimum. Nil if it can't be reached.
    static func openingLays(_ hand: [Card], needed: Int) -> [Lay]? {
        let groups = groups(hand)
        var lays = groups.filter { $0.count >= 3 }
        var pairs = groups.filter { $0.count == 2 }.sorted { $0.canastaPoints > $1.canastaPoints }
        var wilds = wilds(hand)
        while lays.joined().reduce(0, { $0 + $1.canastaPoints }) < needed {
            guard let wild = wilds.popLast() else { return nil }
            if !pairs.isEmpty {
                lays.append(pairs.removeFirst() + [wild])
            } else if let index = lays.firstIndex(where: { $0.count(where: \.isWild) < CanastaSet.maxWilds }) {
                lays[index].append(wild)
            } else {
                return nil
            }
        }
        return lays.compactMap(Lay.init)
    }

    /// Matching cards, new sets, and wild cards only where they finish a canasta.
    private static func usefulLays(_ view: CanastaTurnView) -> [Lay] {
        var table = Table(view.mySets)
        for group in groups(view.hand) where group.count >= 3 || table.sets[group[0].rank] != nil { table.add(group) }
        table.finishCanastas(with: wilds(view.hand))
        return table.lays
    }

    /// The sets that leave one card or none, if that means going out.
    private static func goingOutLays(_ view: CanastaTurnView) -> [Lay]? {
        var table = Table(view.mySets)
        var wilds = wilds(view.hand)
        for group in groups(view.hand) {
            if group.count >= 3 || table.sets[group[0].rank] != nil {
                table.add(group)
            } else if group.count == 2, let wild = wilds.popLast() {
                table.add(group + [wild])
            }
        }
        wilds = table.finishCanastas(with: wilds)
        for wild in wilds {
            // Never spoils a natural canasta.
            guard let rank = table.sets.values.filter({ $0.wildCount < CanastaSet.maxWilds && !($0.isCanasta && $0.isNatural) })
                .max(by: { ($0.cards.count, $0.rank) < ($1.cards.count, $1.rank) })?.rank else { break }
            table.add([wild], to: rank)
        }
        let blackThrees = view.hand.filter(\.isBlackThree)
        if blackThrees.count >= 3 { table.add(blackThrees) }
        let laid = table.lays.flatMap(\.cards)
        guard view.hand.count - laid.count <= 1, table.hasCanasta, laid.canastaPoints >= view.needed else { return nil }
        return table.lays
    }

    /// Without a canasta, two cards must be kept: one to discard and one to hold.
    private static func keepingEnough(_ lays: [Lay], _ view: CanastaTurnView) -> [Lay] {
        var kept = lays
        while !kept.isEmpty {
            var table = Table(view.mySets)
            for lay in kept { table.add(lay.cards, to: lay.rank) }
            let laid = kept.flatMap(\.cards)
            if table.hasCanasta || view.hand.count - laid.count >= 2 { return laid.canastaPoints >= view.needed ? kept : [] }
            kept.removeLast()
        }
        return []
    }

    // MARK: Discarding

    /// The card that helps the other side least and costs this hand least.
    static func chooseDiscard(_ view: CanastaTurnView) -> Card? {
        view.hand.sortedForCanasta.min { cost(of: $0, view) < cost(of: $1, view) }
    }

    private static func cost(of card: Card, _ view: CanastaTurnView) -> Int {
        if card.isWild { return 200 }
        if card.isBlackThree { return -20 } // Blocks the pile for the next player.
        var cost = 15 * (view.hand.count { $0.rank == card.rank } - 1) - card.canastaPoints / 5
        if view.mySets.contains(where: { $0.rank == card.rank }) { cost += 40 }
        if view.theirSets.contains(where: { $0.rank == card.rank }) { cost += 30 + view.discards.count * 3 }
        if view.discards.contains(where: { $0.rank == card.rank }) { cost -= 5 } // Let go before, so probably safe.
        return cost
    }

    // MARK: Helpers

    /// Cards of one rank together, in a fixed order. Threes and wild cards are left out.
    private static func groups(_ hand: [Card]) -> [[Card]] {
        Dictionary(grouping: hand.filter { !$0.isWild && $0.rank != .three }, by: \.rank)
            .sorted { $0.key < $1.key }.map(\.value)
    }

    /// Wild cards, with twos last so they're used first.
    private static func wilds(_ hand: [Card]) -> [Card] { hand.filter(\.isWild).sorted { $0.rank > $1.rank } }

    /// The side's sets as they'd be after some cards are laid.
    private struct Table {
        private(set) var sets: [Rank: CanastaSet]
        private var added: [Rank: [Card]] = [:]

        init(_ sets: [CanastaSet]) { self.sets = Dictionary(uniqueKeysWithValues: sets.map { ($0.rank, $0) }) }

        var hasCanasta: Bool { sets.values.contains(where: \.isCanasta) }

        /// Biggest sets first, so a canasta is down before the last cards go. Black threes come last of all.
        var lays: [Lay] {
            added.map { Lay(cards: $0.value, rank: $0.key) }.sorted {
                ($0.rank == .three ? 0 : 1, sets[$0.rank]?.cards.count ?? 0, $0.rank)
                    > ($1.rank == .three ? 0 : 1, sets[$1.rank]?.cards.count ?? 0, $1.rank)
            }
        }

        mutating func add(_ cards: [Card], to rank: Rank? = nil) {
            guard let rank = rank ?? cards.first(where: { !$0.isWild })?.rank else { return }
            sets[rank, default: CanastaSet(rank: rank, cards: [])].cards += cards
            added[rank, default: []] += cards
        }

        /// Adds wild cards wherever they complete a canasta, and returns those left over.
        @discardableResult
        mutating func finishCanastas(with wilds: [Card]) -> [Card] {
            var wilds = wilds
            for set in sets.values.sorted(by: { ($0.cards.count, $0.rank) > ($1.cards.count, $1.rank) }) where !set.isCanasta {
                let gap = CanastaSet.canastaSize - set.cards.count
                guard gap <= wilds.count, set.wildCount + gap <= CanastaSet.maxWilds else { continue }
                add(Array(wilds.suffix(gap)), to: set.rank)
                wilds.removeLast(gap)
            }
            return wilds
        }
    }
}

private extension CanastaComputerPlayer.Lay {
    init?(_ cards: [Card]) {
        guard let rank = cards.first(where: { !$0.isWild })?.rank else { return nil }
        self.init(cards: cards, rank: rank)
    }
}
