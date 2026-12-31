// How the computer chooses its cards in Cribbage. It only ever sees what a person in its seat could see.

/// Everything one player may know on their turn: never the other hand, nor what the other player put in the crib.
struct CribbageTurnView {
    let hand: [Card]
    let isDealer: Bool
    /// Cards played since the count last went back to nothing.
    let round: [Card]
    /// Cards that could be in the other player's hand.
    let unseen: [Card]
    let otherHandCount: Int
}

extension CribbageGame {
    var turnView: CribbageTurnView? {
        guard let turn else { return nil }
        let own = hands[turn] + kept[turn]
        // A player remembers what they put in the crib themselves.
        let known = own + round.map(\.card) + played.map(\.card) + (phase == .playing ? cribCards(from: turn) + [cutCard] : [])
        return CribbageTurnView(hand: hands[turn], isDealer: turn == dealer, round: round.map(\.card),
                                unseen: Card.deck.filter { !known.contains($0) }, otherHandCount: hands[TwoPlayers.other(than: turn)].count)
    }

    /// Seat 0 always adds to the crib first.
    private func cribCards(from seat: Int) -> [Card] { Array(seat == 0 ? crib.prefix(2) : crib.suffix(2)) }
}

enum CribbageComputerPlayer {
    /// The two cards that leave the best hand on average, allowing for whose crib they go to.
    static func chooseDiscards(_ view: CribbageTurnView) -> [Card] {
        var best: (cards: [Card], worth: Double) = ([], -.infinity)
        for first in view.hand.indices {
            for second in view.hand.indices.dropFirst(first + 1) {
                let thrown = [view.hand[first], view.hand[second]]
                let left = view.hand.filter { !thrown.contains($0) }
                let average = Double(view.unseen.reduce(0) { $0 + CribbageScore.hand(left, starter: $1).total }) / Double(view.unseen.count)
                let worth = average + cribWorth(thrown) * (view.isDealer ? 1 : -1)
                if worth > best.worth { best = (thrown, worth) }
            }
        }
        return best.cards
    }

    /// Roughly what two cards add to a crib.
    private static func cribWorth(_ cards: [Card]) -> Double {
        let order = cards.map(\.rank.cribbageOrder), gap = abs(order[0] - order[1])
        var worth = Double(cards.count { $0.rank == .five }) * 1.8
        if cards.reduce(0, { $0 + $1.rank.cribbageValue }) == 15 { worth += 2 }
        if gap == 0 { worth += 2.4 } else if gap == 1 { worth += 1 } else if gap == 2 { worth += 0.5 }
        return worth
    }

    /// The most points now, less what the other player is likely to score straight after.
    static func chooseCard(_ view: CribbageTurnView) -> Card? {
        let total = view.round.reduce(0) { $0 + $1.rank.cribbageValue }
        return view.hand.filter { total + $0.rank.cribbageValue <= CribbageScore.limit }
            .map { card in (card: card, worth: Double(CribbageScore.play(view.round + [card]).total) - reply(to: view.round + [card], view)) }
            .max { ($0.worth, $0.card.rank.cribbageValue) < ($1.worth, $1.card.rank.cribbageValue) }?.card
    }

    private static func reply(to round: [Card], _ view: CribbageTurnView) -> Double {
        let total = round.reduce(0) { $0 + $1.rank.cribbageValue }
        guard !view.unseen.isEmpty else { return 0 }
        let points = view.unseen.filter { total + $0.rank.cribbageValue <= CribbageScore.limit }
            .reduce(0) { $0 + CribbageScore.play(round + [$1]).total }
        return Double(points * view.otherHandCount) / Double(view.unseen.count)
    }
}
