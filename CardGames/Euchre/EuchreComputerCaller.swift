// How the computer chooses trumps in Euchre, when it plays alone, and what it throws away as dealer.

/// Everything one player may know while trumps are being chosen: never anyone else's hand.
struct EuchreCallingView {
    let seat: Int
    let hand: [Card]
    let dealer: Int
    let upcard: Card
    /// True in the first round, when the turned-up card goes to the dealer.
    let isAccepting: Bool
    let suits: [Suit]
}

extension EuchreGame {
    var callingView: EuchreCallingView? {
        guard let turn, !choosableSuits.isEmpty else { return nil }
        return EuchreCallingView(seat: turn, hand: hands[turn], dealer: dealer, upcard: upcard,
                                 isAccepting: phase == .accepting, suits: choosableSuits)
    }
}

enum EuchreComputerCaller {
    /// Set by playing 18,000 computer-only hands. Below the first, choosing trumps lost points on average;
    /// from the second, playing alone did about as well as playing with a partner, or better.
    static let callLevel = 2.1
    static let aloneLevel = 4.2

    /// The best suit if it's strong enough, or nil to pass.
    static func choose(_ view: EuchreCallingView) -> (suit: Suit, alone: Bool)? {
        let choices = view.suits.map { (suit: $0, tricks: tricks(view, $0)) }
        guard let best = choices.max(by: { $0.tricks < $1.tricks }), best.tricks >= callLevel else { return nil }
        return (best.suit, best.tricks >= aloneLevel)
    }

    static func chooseDiscard(_ hand: [Card], _ trumps: Suit) -> Card? {
        hand.max { strength(hand, without: $0, trumps) < strength(hand, without: $1, trumps) }
    }

    /// The hand's own tricks, allowing for who gets the turned-up card.
    static func tricks(_ view: EuchreCallingView, _ trumps: Suit) -> Double {
        let own = HandStrength.tricks(view.hand, Strain(trumps))
        guard view.isAccepting else { return own }
        let bonus = HandStrength.trumpValue(Strain(trumps).strength(of: view.upcard))
        switch view.dealer {
        case view.seat:
            let withCard = view.hand + [view.upcard]
            return chooseDiscard(withCard, trumps).map { strength(withCard, without: $0, trumps) } ?? own
        case Seats.partner(of: view.seat):
            return own + bonus * 0.5
        default:
            return own - bonus * 0.5
        }
    }

    private static func strength(_ hand: [Card], without card: Card, _ trumps: Suit) -> Double {
        // The tiny extra breaks ties in favour of keeping higher cards.
        HandStrength.tricks(hand.filter { $0 != card }, Strain(trumps)) - Double(card.rank.rawValue) * 0.001
    }
}
