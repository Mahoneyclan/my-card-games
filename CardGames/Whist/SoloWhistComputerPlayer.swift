// How the computer plays its cards in Solo Whist. It only ever sees what a person in its seat could see.

/// Everything one player may know on their turn: never anyone else's hand, unless it's face up.
struct SoloWhistTurnView {
    let contract: SoloAuction.Contract
    let cards: TrumpTurnView
    /// The bidder's cards in misère ouverte, once they're face up. Nil the rest of the time.
    let faceUp: [Card]?
}

extension SoloWhistGame {
    var turnView: SoloWhistTurnView? {
        guard phase == .playing, let turn, let table, let contract else { return nil }
        let faceUp = faceUpSeat.flatMap { $0 == turn ? nil : hands[$0] }
        let known = hands[turn] + trick.cards + played
        let view = TrumpTurnView(seat: turn, hand: hands[turn], table: table,
                                 unseen: Card.deck.filter { !known.contains($0) }, voids: voids,
                                 maker: contract.bidder, allies: contract.friends(of: turn))
        return SoloWhistTurnView(contract: contract, cards: view, faceUp: faceUp)
    }
}

enum SoloWhistComputerPlayer {
    static func chooseCard(_ view: SoloWhistTurnView) -> Card? {
        guard view.contract.bid.isMisere else { return TrumpComputerPlayer.chooseCard(view.cards) }
        return view.contract.bidder == view.cards.seat ? loseEveryTrick(view.cards) : catchBidder(view)
    }

    // MARK: Misère bidder

    private static func loseEveryTrick(_ view: TrumpTurnView) -> Card? {
        let trick = view.table.trick, legal = trick.legalCards(in: view.hand)
        guard let winning = trick.winningCard else {
            // Lead the card most likely to be beaten.
            return legal.max { leadSafety($0, view.unseen) < leadSafety($1, view.unseen) }
        }
        guard legal.first?.suit == winning.suit else { return mostDangerous(in: view.hand, unseen: view.unseen) }
        // The highest card that still loses. If they all win, the lowest, hoping somebody plays higher.
        return highest(legal.filter { $0.rank < winning.rank }) ?? lowest(legal)
    }

    private static func leadSafety(_ card: Card, _ unseen: [Card]) -> Int {
        let suit = unseen.filter { $0.suit == card.suit }
        return suit.count { $0.rank > card.rank } - 2 * suit.count { $0.rank < card.rank }
    }

    private static func mostDangerous(in hand: [Card], unseen: [Card]) -> Card? {
        let dangers = Dictionary(uniqueKeysWithValues: Suit.allCases.map { ($0, danger($0, in: hand, unseen: unseen)) })
        return hand.max { a, b in
            guard let suitA = a.suit, let suitB = b.suit else { return false }
            return (dangers[suitA] ?? 0, a.rank) < (dangers[suitB] ?? 0, b.rank)
        }
    }

    /// How easily a misère hand could be made to win a trick in a suit. Zero is safe: whenever the others lead a low
    /// card, there's a lower one to play under it. Each lead uses up one card, so the lowest matters most.
    static func danger(_ suit: Suit, in hand: [Card], unseen: [Card]) -> Int {
        let others = unseen.filter { $0.suit == suit }
        let own = hand.filter { $0.suit == suit }.sorted { $0.rank < $1.rank }
        return own.enumerated().map { index, card in others.count { $0.rank < card.rank } - index }.max().map { max(0, $0) } ?? 0
    }

    // MARK: Misère defenders

    private static func catchBidder(_ view: SoloWhistTurnView) -> Card? {
        let cards = view.cards, trick = cards.table.trick, legal = trick.legalCards(in: cards.hand)
        let bidder = view.contract.bidder
        guard let winning = trick.winningCard else {
            return legal.max { leadThreat($0, view) < leadThreat($1, view) }
        }
        guard legal.first?.suit == winning.suit else { return highest(legal) } // Keep low cards, which force the bidder to win.
        let under = legal.filter { $0.rank < winning.rank }
        // Stay under the bidder if they're winning, and keep the trick low if they're still to play.
        if trick.winningSeat == bidder { return highest(under) ?? highest(legal) }
        if trick.card(from: bidder) != nil { return highest(legal) }
        return highest(under) ?? lowest(legal)
    }

    /// How likely a lead is to leave the bidder with nothing low enough to play under it.
    private static func leadThreat(_ card: Card, _ view: SoloWhistTurnView) -> Int {
        guard let suit = card.suit, !view.cards.voids[view.contract.bidder].contains(suit) else { return -100 }
        if let faceUp = view.faceUp {
            let held = faceUp.filter { $0.suit == suit }
            guard !held.isEmpty else { return -100 }
            return held.count { $0.rank < card.rank } == 0 ? 100 - card.rank.rawValue : -10 * held.count { $0.rank < card.rank }
        }
        let others = view.cards.unseen.filter { $0.suit == suit }
        return others.isEmpty ? -100 : -others.count { $0.rank < card.rank }
    }

    private static func highest(_ cards: [Card]) -> Card? { cards.max { $0.rank < $1.rank } }
    private static func lowest(_ cards: [Card]) -> Card? { cards.min { $0.rank < $1.rank } }
}
