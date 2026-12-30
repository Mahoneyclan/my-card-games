// Shared by games with bowers. Following suit and winning a trick when there are trumps, bowers and a joker.

struct TrumpTrick {
    let trick: Trick
    let strain: Strain
    /// The suit named for a joker that was led in no trumps.
    var jokerSuit: Suit?

    var ledSuit: Suit? {
        guard let first = trick.cards.first else { return nil }
        return strain.suit(of: first) ?? jokerSuit
    }

    /// Follow suit if you can. In no trumps the joker can stand for any suit, so it can always be played.
    func legalCards(in hand: [Card]) -> [Card] {
        guard let ledSuit else { return hand }
        let following = hand.filter { strain.suit(of: $0) == ledSuit }
        guard !following.isEmpty else { return hand }
        return following + hand.filter { strain == .noTrumps && $0 == .joker }
    }

    var winningCard: Card? {
        trick.cards.max { power(of: $0) < power(of: $1) }
    }

    var winningSeat: Int? {
        winningCard.flatMap(trick.seat(playing:))
    }

    /// Trumps beat the suit that was led, which beats everything else. The joker beats the lot.
    func power(of card: Card) -> Int {
        if card == .joker { return 1000 }
        let suit = strain.suit(of: card)
        if suit == strain.suit { return 200 + strain.strength(of: card) }
        return suit == ledSuit ? 100 + strain.strength(of: card) : 0
    }
}

extension [Card] {
    /// Side suits first, then trumps, each low to high, so bowers and the joker sit with trumps.
    func sorted(for strain: Strain) -> [Card] {
        let suits = Suit.allCases.filter { $0 != strain.suit } + [strain.suit].compactMap { $0 }
        return suits.flatMap { suit in
            filter { strain.suit(of: $0) == suit }.sorted { strain.strength(of: $0) < strain.strength(of: $1) }
        } + filter { strain.suit(of: $0) == nil }
    }
}
