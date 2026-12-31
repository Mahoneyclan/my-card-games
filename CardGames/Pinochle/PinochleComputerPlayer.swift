// How the computer plays Pinochle. It only ever sees what a person in its seat could see.

/// Everything one player may know on their turn: never the other hand, or what's left to draw.
struct PinochleTurnView {
    let hand: [Card]
    let trumps: Suit
    let legal: [Card]
    /// The card the other player led, if it's this player's turn to answer it.
    let led: Card?
    /// Cards that could be in the other player's hand. Once the stock has gone, that's exactly their hand.
    let unseen: [Card]
    let isPlayOut: Bool
    let claimed: [PinochleMeld]
}

extension PinochleGame {
    var turnView: PinochleTurnView? {
        guard phase == .playing, let turn else { return nil }
        let known = hands[turn] + trick + taken.flatMap { $0 } + [upcard].compactMap { $0 }
        return PinochleTurnView(hand: hands[turn], trumps: trumps, legal: legalCards, led: trick.first,
                                unseen: Self.deck.filter { !known.contains($0) }, isPlayOut: isPlayOut, claimed: melds[turn])
    }
}

enum PinochleComputerPlayer {
    static func chooseCard(_ view: PinochleTurnView) -> Card? {
        view.led.map { answer($0, view) } ?? lead(view)
    }

    private static func lead(_ view: PinochleTurnView) -> Card? {
        if view.isPlayOut {
            // Cards the other player can't beat, cashing the best points first. Otherwise the cheapest.
            let winners = view.legal.filter { card in !canBeBeaten(card, view) }
            if let best = winners.max(by: { ($0.rank.pinochlePoints, $1.rank.pinochleStrength) < ($1.rank.pinochlePoints, $0.rank.pinochleStrength) }) { return best }
        }
        return view.legal.min { cost($0, view) < cost($1, view) }
    }

    private static func answer(_ led: Card, _ view: PinochleTurnView) -> Card? {
        let cheapest = view.legal.min { cost($0, view) < cost($1, view) }
        let winners = view.legal.filter { beats($0, led, trumps: view.trumps) }
        // In the play-out, a winning card also scores for itself, so win with the most points unless it takes a trump.
        guard let winner = winners.min(by: { winningCost($0, view) < winningCost($1, view) }) else { return cheapest }
        // Winning is worth the points on the table and, before the stock runs out, the chance to claim a meld.
        let isMeldWaiting = !view.isPlayOut && !PinochleMelds.available(hand: view.hand.filter { $0 != winner }, claimed: view.claimed, trumps: view.trumps).isEmpty
        let gain = Double(led.rank.pinochlePoints) + (isMeldWaiting ? 25 : 2)
        return gain >= winningCost(winner, view) || view.isPlayOut ? winner : cheapest
    }

    private static func beats(_ second: Card, _ first: Card, trumps: Suit) -> Bool {
        second.suit == first.suit ? second.rank.pinochleStrength > first.rank.pinochleStrength : second.suit == trumps
    }

    /// Only used once the stock has gone, when the other hand can be worked out.
    private static func canBeBeaten(_ card: Card, _ view: PinochleTurnView) -> Bool {
        let following = view.unseen.filter { $0.suit == card.suit }
        return (following.isEmpty ? view.unseen : following).contains { beats($0, card, trumps: view.trumps) }
    }

    /// What's lost by giving a card away: its points, its strength as a trump, and any melds it could still help make.
    private static func cost(_ card: Card, _ view: PinochleTurnView) -> Double {
        Double(card.rank.pinochlePoints) + usefulness(card, view)
    }

    /// The same for a card that wins the trick, which keeps its own points.
    private static func winningCost(_ card: Card, _ view: PinochleTurnView) -> Double {
        usefulness(card, view) - Double(card.rank.pinochlePoints) * 0.5
    }

    private static func usefulness(_ card: Card, _ view: PinochleTurnView) -> Double {
        let trump = card.suit == view.trumps ? 6 + Double(card.rank.pinochleStrength) : 0
        guard !view.isPlayOut else { return trump }
        return trump + meldHope(card, view)
    }

    /// Points a card could still bring in melds, less for each card that's missing.
    private static func meldHope(_ card: Card, _ view: PinochleTurnView) -> Double {
        let hasTwin = view.hand.contains { $0 != card && $0.rank == card.rank && $0.suit == card.suit }
        if hasTwin { return 0 }
        let hopes = PinochleMeldKind.allCases.flatMap { kind in
            kind.patterns(trumps: view.trumps).filter { $0.contains { $0.rank == card.rank && $0.suit == card.suit } }.map { pattern -> Double in
                guard !view.claimed.contains(where: { $0.kind.group == kind.group && $0.kind.points >= kind.points && $0.cards.contains(card) }) else { return 0 }
                let missing = pattern.filter { wanted in !view.hand.contains { $0.rank == wanted.rank && $0.suit == wanted.suit } }
                let canCome = missing.allSatisfy { wanted in view.unseen.contains { $0.rank == wanted.rank && $0.suit == wanted.suit } }
                return canCome ? Double(kind.points) * [1, 0.35, 0.1, 0.03, 0][min(missing.count, 4)] : 0
            }
        }
        return hopes.max() ?? 0
    }
}
