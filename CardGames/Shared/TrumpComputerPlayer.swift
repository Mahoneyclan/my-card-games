// How the computer plays its cards when there are partners and trumps. Shared by Five Hundred and Euchre. It only ever sees what a person in its seat could see.

/// Everything one player may know on their turn: never anyone else's hand.
struct TrumpTurnView {
    let seat: Int
    let hand: [Card]
    let table: TrumpTrick
    /// Cards that could still be in someone else's hand.
    let unseen: [Card]
    let voids: [Set<Suit>]
    /// The player who chose trumps.
    let maker: Int
    /// The suits a led joker could stand for, when there are no trumps.
    var jokerSuits: [Suit] = []
}

enum TrumpComputerPlayer {
    static func chooseCard(_ view: TrumpTurnView) -> Card? {
        view.table.trick.cards.isEmpty ? lead(view) : follow(view)
    }

    /// For a joker led in no trumps: the suit it holds most of.
    static func chooseJokerSuit(_ view: TrumpTurnView) -> Suit? {
        view.jokerSuits.max { a, b in view.hand.count { $0.suit == a } < view.hand.count { $0.suit == b } }
    }

    // MARK: Leading

    private static func lead(_ view: TrumpTurnView) -> Card? {
        let strain = view.table.strain
        let trumps = view.hand.filter { isTrump($0, strain) }.sorted { strain.strength(of: $0) < strain.strength(of: $1) }
        let others = view.hand.filter { !isTrump($0, strain) && $0 != .joker }
        let isAttacking = Seats.side(of: view.seat) == Seats.side(of: view.maker)

        // The bidding side draws out the other side's trumps, so its aces are safe.
        if isAttacking, let highest = trumps.last, opponentsMayHaveTrumps(view) {
            if isBest(highest, view) { return highest }
            if view.seat == view.maker, trumps.count >= 4 { return trumps.first }
        }
        let winners = others.filter { isBest($0, view) && !mayBeTrumped($0, view) }
        if let winner = winners.max(by: { suitCount($0, view) < suitCount($1, view) }) { return winner }
        // Nothing sure to win. The bidding side leads low from its longest suit; the others from their shortest,
        // hoping to trump it later.
        let isLongest = isAttacking || strain == .noTrumps
        let low = others.min { a, b in
            let lengthA = suitCount(a, view), lengthB = suitCount(b, view)
            if lengthA != lengthB { return isLongest ? lengthA > lengthB : lengthA < lengthB }
            return a.rank < b.rank
        }
        return low ?? trumps.last ?? view.hand.first
    }

    // MARK: Following

    private static func follow(_ view: TrumpTurnView) -> Card? {
        let table = view.table
        let legal = table.legalCards(in: view.hand)
        guard let winning = table.winningCard, let cheapest = legal.min(by: { worth($0, view) < worth($1, view) }) else {
            return legal.first
        }
        let isLast = table.trick.isLastToPlay
        let isPartnerWinning = table.winningSeat == Seats.partner(of: view.seat)
        if isPartnerWinning, isLast || isBest(winning, view) { return cheapest }

        let winners = legal.filter { table.power(of: $0) > table.power(of: winning) }
            .sorted { table.power(of: $0) < table.power(of: $1) }
        guard let lowest = winners.first, let highest = winners.last else { return cheapest }
        if isLast { return lowest }
        let sure = winners.first { isBest($0, view) && !mayBeTrumped($0, view) }
        if isPartnerWinning {
            // Partner may still be beaten. Help only if it doesn't cost the joker or a bower.
            return sure.flatMap { table.strain.strength(of: $0) <= Rank.ace.rawValue ? $0 : nil } ?? cheapest
        }
        if let sure { return sure }
        // Trumping in, or third to play: try to win. Second to play: leave it to partner,
        // unless they're sitting out.
        if isTrump(lowest, table.strain), table.ledSuit != table.strain.suit { return lowest }
        let hasPartner = table.trick.sittingOut != Seats.partner(of: view.seat)
        return table.trick.cards.count == 2 || !hasPartner ? highest : cheapest
    }

    /// How sorry it would be to lose a card.
    private static func worth(_ card: Card, _ view: TrumpTurnView) -> Int {
        let strain = view.table.strain
        if card == .joker { return 1000 }
        if isTrump(card, strain) { return 200 + strain.strength(of: card) }
        return (isBest(card, view) ? 100 : 0) + card.rank.rawValue
    }

    // MARK: What can be worked out from the cards seen

    private static func isTrump(_ card: Card, _ strain: Strain) -> Bool {
        strain != .noTrumps && strain.suit(of: card) == strain.suit
    }

    /// No higher card of its suit is still out.
    private static func isBest(_ card: Card, _ view: TrumpTurnView) -> Bool {
        let strain = view.table.strain
        return !view.unseen.contains {
            strain.suit(of: $0) == strain.suit(of: card) && strain.strength(of: $0) > strain.strength(of: card)
        }
    }

    private static func opponents(_ view: TrumpTurnView) -> [Int] { [1, 3].map { (view.seat + $0) % Trick.seatCount } }

    private static func opponentsMayHaveTrumps(_ view: TrumpTurnView) -> Bool {
        guard let trumps = view.table.strain.suit else { return false }
        return view.unseen.contains { isTrump($0, view.table.strain) }
            && opponents(view).contains { !view.voids[$0].contains(trumps) }
    }

    /// An opponent still to play is out of this suit and could have a trump.
    private static func mayBeTrumped(_ card: Card, _ view: TrumpTurnView) -> Bool {
        let strain = view.table.strain
        guard let trumps = strain.suit, let suit = strain.suit(of: card), suit != trumps,
              view.unseen.contains(where: { isTrump($0, strain) }) else { return false }
        return opponents(view).contains {
            view.table.trick.card(from: $0) == nil && view.voids[$0].contains(suit) && !view.voids[$0].contains(trumps)
        }
    }

    private static func suitCount(_ card: Card, _ view: TrumpTurnView) -> Int {
        let strain = view.table.strain
        return view.hand.count { strain.suit(of: $0) == strain.suit(of: card) }
    }
}
