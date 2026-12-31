// How the computer plays Casino. It only ever sees what a person in its seat could see.

/// Everything one player may know on their turn: never the other hand, or what's left to deal.
struct CasinoTurnView {
    let seat: Int
    let hand: [Card]
    let loose: [Card]
    let builds: [CasinoBuild]
    /// Cards that could be in the other player's hand.
    let unseen: [Card]
    let otherHandCount: Int
    /// Every move the rules allow with this hand.
    let moves: [CasinoMove]
}

extension CasinoGame {
    var turnView: CasinoTurnView? {
        guard let turn else { return nil }
        let known = hands[turn] + loose + builds.flatMap(\.cards) + captured.flatMap { $0 }
        return CasinoTurnView(seat: turn, hand: hands[turn], loose: loose, builds: builds,
                              unseen: Card.deck.filter { !known.contains($0) }, otherHandCount: hands[TwoPlayers.other(than: turn)].count,
                              moves: hands[turn].flatMap(sensibleMoves))
    }

    /// The best take for a card, the builds it can make with a group from the table, and leaving it.
    private func sensibleMoves(for card: Card) -> [CasinoMove] {
        var found = [CasinoRules.bestTake(by: card, loose: loose, builds: builds)].compactMap { $0 }
        if let own = card.rank.casinoValue, let turn {
            for value in Set(hands[turn].filter { $0 != card }.compactMap(\.rank.casinoValue)) where value >= own {
                let same = Set(builds.indices.filter { builds[$0].value == value }.prefix(1))
                let groups = value == own ? CasinoRules.sums(of: loose, value: value) + [[]] : CasinoRules.sums(of: loose, value: value - own)
                found += groups.map { CasinoMove(card: card, kind: .build(value: value), loose: Set($0), builds: same) }
                found += builds.indices.filter { builds[$0].value + own == value }.map {
                    CasinoMove(card: card, kind: .build(value: value), builds: same.union([$0]))
                }
            }
        }
        return (found + [CasinoMove(card: card, kind: .leave)]).filter(isAllowed)
    }
}

enum CasinoComputerPlayer {
    /// The most points now, allowing for what each move leaves the other player.
    static func chooseMove(_ view: CasinoTurnView) -> CasinoMove? {
        view.moves.map { (move: $0, worth: worth($0, view)) }.max { $0.worth < $1.worth }?.move
    }

    private static func worth(_ move: CasinoMove, _ view: CasinoTurnView) -> Double {
        var loose = view.loose.filter { !move.loose.contains($0) }
        var builds = view.builds.indices.filter { !move.builds.contains($0) }.map { view.builds[$0] }
        let used = view.loose.filter(move.loose.contains) + move.builds.flatMap { view.builds[$0].cards } + [move.card]
        var gain = 0.0
        switch move.kind {
        case .take:
            gain = CasinoRules.total(used) + (loose.isEmpty && builds.isEmpty ? 1 : 0)
        case .build(let value):
            builds.append(CasinoBuild(value: value, groups: [used], owner: view.seat))
            // It's worth taking next turn, with the card kept for it, unless the other player gets there first.
            let others = view.unseen.count { $0.rank.casinoValue == value }
            let isSafe = 1 - chance(others, view)
            gain = isSafe * 0.9 * (CasinoRules.total(used) + CasinoRules.total(view.hand.filter { $0.rank.casinoValue == value && $0 != move.card }.suffix(1)))
        case .leave:
            loose.append(move.card)
        }
        return gain - likelyReply(loose: loose, builds: builds, view)
    }

    /// The chance the other player holds at least one of this many unseen cards.
    private static func chance(_ count: Int, _ view: CasinoTurnView) -> Double {
        guard count > 0, !view.unseen.isEmpty else { return 0 }
        return min(1, Double(count * view.otherHandCount) / Double(view.unseen.count))
    }

    /// The best the other player could take next, weighed by how likely they are to hold the card for it.
    private static func likelyReply(loose: [Card], builds: [CasinoBuild], _ view: CasinoTurnView) -> Double {
        var worst = 0.0, sum = 0.0
        for (_, cards) in Dictionary(grouping: view.unseen, by: \.rank) {
            guard let card = cards.first, let take = CasinoRules.bestTake(by: card, loose: loose, builds: builds) else { continue }
            let taken = Array(take.loose) + take.builds.flatMap { builds[$0].cards }
            let isSweep = taken.count == loose.count + builds.reduce(0) { $0 + $1.cards.count }
            let loss = chance(cards.count, view) * (CasinoRules.total(taken) + (isSweep ? 1 : 0))
            sum += loss
            worst = max(worst, loss)
        }
        return (worst + sum) / 2 // They can only take one of them, but any will do.
    }
}
