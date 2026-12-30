// Canasta's rules for laying sets and taking the discard pile (rulebook pages 51–53).
import Foundation

extension CanastaGame {
    // MARK: Making sets

    /// Lays cards from the hand as a new set, or adds them to one the side already has.
    /// Wild cards alone need `rank` to say which set they join.
    mutating func lay(_ cards: [Card], onto rank: Rank? = nil) throws {
        guard phase == .draw || phase == .meld, !cards.isEmpty, Set(cards).isSubset(of: hands[turn]) else {
            throw MoveError.notAllowed("You can't lay those cards now")
        }
        guard let rank = rank ?? cards.first(where: { !$0.isWild })?.rank else {
            throw MoveError.notAllowed("A set needs at least two cards that aren't wild")
        }
        let changed = try Self.adding(cards, rank: rank, to: sets[side])
        try checkEnoughLeft(hands[turn].count - cards.count, sets: changed)
        if rank == .three, hands[turn].count - cards.count > 1 {
            throw MoveError.notAllowed("Black 3s can only be laid when you go out")
        }
        sets[side] = changed
        hands[turn].removeAll(where: cards.contains)
        laidThisTurn += cards
    }

    /// Takes back the cards laid on one set this turn. If the rest isn't a set, everything laid on it goes back.
    mutating func takeBack(_ rank: Rank) {
        guard let index = sets[side].firstIndex(where: { $0.rank == rank }) else { return }
        let back = sets[side][index].cards.filter(laidThisTurn.contains)
        sets[side][index].cards.removeAll(where: back.contains)
        if sets[side][index].cards.isEmpty { sets[side].remove(at: index) }
        laidThisTurn.removeAll(where: back.contains)
        hands[turn] += back
    }

    mutating func takeBackAll() {
        for rank in sets[side].map(\.rank) { takeBack(rank) }
    }

    private static func adding(_ cards: [Card], rank: Rank, to sets: [CanastaSet]) throws -> [CanastaSet] {
        var sets = sets
        let index = sets.firstIndex { $0.rank == rank }
        var set = index.map { sets[$0] } ?? CanastaSet(rank: rank, cards: [])
        set.cards = (set.cards + cards).sortedForCanasta
        if let problem = set.problem { throw MoveError.notAllowed(problem) }
        if let index { sets[index] = set } else { sets.append(set) }
        return sets
    }

    /// Without a canasta nobody may go out, so a card must be left after the discard.
    private func checkEnoughLeft(_ count: Int, sets: [CanastaSet]) throws {
        let needed = phase == .draw && !stock.isEmpty ? 1 : 2 // One more card is still to come.
        if count < needed, !sets.contains(where: \.isCanasta) {
            throw MoveError.notAllowed("Keep two cards: your side needs a canasta before you can go out")
        }
    }

    // MARK: Taking the discard pile

    /// Frozen for everyone by a wild card or red three in the pile, and for a side with no sets yet.
    var isFrozen: Bool { isFrozenForAll || !hasOpened[side] }
    var isFrozenForAll: Bool { discards.contains { $0.isWild || $0.isRedThree } }

    /// Takes the whole pile, using its top card with these cards from the hand.
    mutating func takePile(using cards: [Card]) throws {
        guard phase == .draw, let top = discards.last, Set(cards).isSubset(of: hands[turn]) else {
            throw MoveError.notAllowed("You can't take the discards now")
        }
        if top.isBlackThree { throw MoveError.notAllowed("A black 3 on top blocks the discards") }
        let rank = top.isWild ? cards.first { !$0.isWild }?.rank : top.rank
        let naturals = cards.filter { !$0.isWild }
        guard let rank, rank != .three, naturals.allSatisfy({ $0.rank == rank }),
              naturals.count >= 2 || !(isFrozen || top.isWild) else {
            let which = top.isWild ? "two matching cards" : "two \(top.rank.pluralName)"
            throw MoveError.notAllowed("Tap \(which) in your hand first, then the discards")
        }
        let changed = try Self.adding(cards + [top], rank: rank, to: sets[side])
        if let opening {
            let points = changed.reduce(0) { $0 + $1.cards.canastaPoints }
            guard points >= opening.needed else {
                throw MoveError.notAllowed("Your side's first sets need \(opening.needed) points. These have \(points)")
            }
        }
        let rest = Array(discards.dropLast())
        let kept = rest.filter { !$0.isRedThree }
        let left = hands[turn].count - cards.count + kept.count
        if left < 2, !changed.contains(where: \.isCanasta) {
            throw MoveError.notAllowed("Keep two cards: your side needs a canasta before you can go out")
        }
        sets[side] = changed
        hands[turn].removeAll(where: cards.contains)
        hands[turn] += kept
        redThrees[side] += rest.filter(\.isRedThree)
        discards = []
        drawn = kept
        tookPile = true
        hasOpened[side] = true
        laidThisTurn = [] // The pile was taken on the strength of these, so they stay down.
        phase = .meld
    }

    /// The smallest groups of cards from the hand that could take the pile, best first. An empty group means the
    /// top card simply joins a set. A side with no sets may still fall short of its minimum.
    var waysToTakePile: [[Card]] {
        guard phase == .draw, let top = discards.last, !top.isBlackThree else { return [] }
        let hand = hands[turn].sortedForCanasta
        let ranks = top.isWild ? Rank.allCases.filter { $0 != .two && $0 != .three && $0 != .joker } : [top.rank]
        var ways = ranks.map { rank in Array(hand.filter { $0.rank == rank }.prefix(2)) }.filter { $0.count == 2 }
        if !isFrozen {
            if sets[side].contains(where: { $0.rank == top.rank }) { ways.insert([], at: 0) }
            if let match = hand.first(where: { $0.rank == top.rank }), let wild = hand.first(where: { $0.rank == .two }) ?? hand.first(where: \.isWild) {
                ways.append([match, wild])
            }
        }
        return ways.filter { way in
            var trial = self
            do { try trial.takePile(using: way) } catch {
                // Short of the minimum: other sets could still make it up, so it's a possible way.
                return !hasOpened[side] && (try? Self.adding(way + [top], rank: way.first?.rank ?? top.rank, to: sets[side])) != nil
            }
            return true
        }
    }
}

extension Rank {
    /// Such as "6s" or "Kings".
    var pluralName: String { "\(name)s" }
}
