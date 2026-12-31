// The rules of four-handed Canasta (rulebook pages 50–55): drawing, making sets, discarding and going out.
import Foundation

struct CanastaGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        /// Take a card from the stock, or the whole discard pile.
        case draw
        /// Make sets, then discard.
        case meld
        case handOver, gameOver
    }

    /// The words are shown to the player.
    enum MoveError: Error, Equatable { case notAllowed(String) }

    struct HandResult: Codable, Equatable, Sendable {
        /// Nil when the stock ran out.
        let wentOut: Int?
        let isConcealed: Bool
        let sides: [CanastaSideScore]
    }

    static let handSize = 11
    static let target = 5000
    static let goingOutBonus = 100

    /// Two packs and four jokers, each marked so identical cards can be told apart.
    static let deck: [Card] = (1...2).flatMap { copy in Card.deck.map { Card(rank: $0.rank, suit: $0.suit, copy: copy) } }
        + (1...4).map { Card(rank: .joker, suit: nil, copy: $0) }

    var hands: [[Card]]
    var stock: [Card]
    /// The last card is the one on top.
    var discards: [Card]
    /// Each side's sets.
    var sets: [[CanastaSet]] = [[], []]
    var redThrees: [[Card]] = [[], []]
    /// Whether each side has met its minimum for the hand.
    var hasOpened = [false, false]
    /// Players who had laid cards in an earlier turn, who can't go out concealed.
    var hasLaid = [false, false, false, false]
    private(set) var dealer: Int
    var turn: Int
    var phase = Phase.draw
    /// Cards that joined the hand this turn.
    var drawn: [Card] = []
    var tookPile = false
    /// Cards laid from the hand this turn, which can still be taken back.
    var laidThisTurn: [Card] = []
    private(set) var scores: [Int]
    private(set) var handNumber = 1
    private(set) var result: HandResult?

    init(hands: [[Card]], stock: [Card], discards: [Card], dealer: Int, scores: [Int] = [0, 0]) {
        self.hands = hands
        self.stock = stock
        self.discards = discards
        self.dealer = dealer
        self.scores = scores
        turn = Seats.left(of: dealer)
    }

    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0..<4, using: &generator), scores: [0, 0], using: &generator)
    }

    private init(dealer: Int, scores: [Int], using generator: inout some RandomNumberGenerator) {
        var deck = Self.deck.shuffled(using: &generator)
        var hands = [[Card]](repeating: [], count: 4)
        for index in 0..<(Self.handSize * 4) { hands[(dealer + 1 + index) % 4].append(deck.removeLast()) }
        // A wild card or red three can't start the pile alone, so another card goes on top.
        var pile = [deck.removeLast()]
        while let top = pile.last, top.isWild || top.isRedThree { pile.append(deck.removeLast()) }
        self.init(hands: hands, stock: deck, discards: pile, dealer: dealer, scores: scores)
        // Red threes that were dealt are laid down and replaced.
        for seat in hands.indices {
            while let three = self.hands[seat].first(where: \.isRedThree), let card = stock.popLast() {
                self.hands[seat].removeAll { $0 == three }
                redThrees[Seats.side(of: seat)].append(three)
                self.hands[seat].append(card)
            }
        }
    }

    // MARK: Drawing

    mutating func drawFromStock() throws {
        guard phase == .draw, !stock.isEmpty else { throw MoveError.notAllowed("There's nothing to draw") }
        while let card = stock.popLast() {
            if card.isRedThree {
                redThrees[side].append(card)
            } else {
                hands[turn].append(card)
                drawn = [card]
                phase = .meld
                return
            }
        }
        endWithoutGoingOut() // The last card was a red three, so there was nothing left to replace it.
    }

    /// Finishes the hand when the stock is empty and the player doesn't take the pile.
    mutating func endHand() throws {
        guard phase == .draw, stock.isEmpty else { throw MoveError.notAllowed("The hand isn't over yet") }
        endWithoutGoingOut()
    }

    // MARK: Ending a turn

    mutating func discard(_ card: Card) throws {
        guard phase == .meld, let index = hands[turn].firstIndex(of: card) else {
            throw MoveError.notAllowed("You can't discard that now")
        }
        let isGoingOut = hands[turn].count == 1
        try checkTurnCanEnd(goingOut: isGoingOut)
        hands[turn].remove(at: index)
        discards.append(card)
        if isGoingOut { finishHand(wentOut: turn) } else { passTurn() }
    }

    /// Going out with every card in a set and none left to discard.
    mutating func goOut() throws {
        guard phase == .meld, hands[turn].isEmpty else { throw MoveError.notAllowed("You still have cards in your hand") }
        try checkTurnCanEnd(goingOut: true)
        finishHand(wentOut: turn)
    }

    private func checkTurnCanEnd(goingOut: Bool) throws {
        if let opening, opening.points > 0, opening.points < opening.needed {
            throw MoveError.notAllowed("Your side's first sets need \(opening.needed) points. These have \(opening.points)")
        }
        if goingOut, !hasCanasta { throw MoveError.notAllowed("Your side needs a canasta before you can go out") }
        if !goingOut, sets[side].contains(where: { $0.rank == .three }) {
            throw MoveError.notAllowed("Black 3s can only be laid when you go out")
        }
    }

    private mutating func passTurn() {
        if !sets[side].isEmpty { hasOpened[side] = true }
        if !laidThisTurn.isEmpty || tookPile { hasLaid[turn] = true }
        turn = Seats.left(of: turn)
        phase = .draw
        startTurn()
        // Nothing to draw, and no way to take the pile: the hand is over.
        if stock.isEmpty, waysToTakePile.isEmpty { finishHand(wentOut: nil) }
    }

    private mutating func startTurn() {
        drawn = []
        laidThisTurn = []
        tookPile = false
    }

    private mutating func endWithoutGoingOut() {
        takeBackAll() // Sets started before drawing never became part of a turn.
        finishHand(wentOut: nil)
    }

    private mutating func finishHand(wentOut: Int?) {
        let isConcealed = wentOut.map { !hasLaid[$0] } ?? false
        let sides = (0...1).map { side in
            let isOut = wentOut.map(Seats.side(of:)) == side
            return CanastaSideScore(sets: sets[side], redThreeCount: redThrees[side].count,
                                    goingOut: isOut ? Self.goingOutBonus * (isConcealed ? 2 : 1) : 0,
                                    left: hands[side] + hands[side + 2])
        }
        result = HandResult(wentOut: wentOut, isConcealed: isConcealed, sides: sides)
        for side in 0...1 { scores[side] += sides[side].total }
        phase = winningSide == nil ? .handOver : .gameOver
        startTurn()
    }

    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        var next = CanastaGame(dealer: Seats.left(of: dealer), scores: scores, using: &generator)
        next.handNumber = handNumber + 1
        self = next
    }
}

extension CanastaGame {
    /// The side whose turn it is.
    var side: Int { Seats.side(of: turn) }
    var hasCanasta: Bool { sets[side].contains(where: \.isCanasta) }

    /// The higher score wins once a side reaches 5,000. A tie means another hand.
    var winningSide: Int? {
        guard scores.max() ?? 0 >= Self.target, scores[0] != scores[1] else { return nil }
        return scores[0] > scores[1] ? 0 : 1
    }

    /// Table B on page 55: what a side's first sets must add up to.
    static func openingMinimum(score: Int) -> Int {
        switch score {
        case ..<0: 15
        case ..<1500: 50
        case ..<3000: 90
        default: 120
        }
    }

    /// Progress towards the first sets of the side whose turn it is. Nil once they're down.
    var opening: (points: Int, needed: Int)? {
        guard !hasOpened[side] else { return nil }
        return (sets[side].reduce(0) { $0 + $1.cards.canastaPoints }, Self.openingMinimum(score: scores[side]))
    }

    var kind: GameKind { .canasta }
    var outcome: GameOutcome? { winningSide.map { $0 == 0 ? .won : .lost } }

    var isConsistent: Bool {
        let isFinished = phase == .handOver || phase == .gameOver
        guard hands.count == 4, sets.count == 2, redThrees.count == 2, hasOpened.count == 2, hasLaid.count == 4,
              scores.count == 2, (0..<4).contains(dealer), (0..<4).contains(turn),
              isFinished == (result != nil), result.map({ $0.sides.count == 2 }) ?? true,
              sets.allSatisfy({ side in side.allSatisfy { $0.problem == nil } && Set(side.map(\.rank)).count == side.count }),
              Set(laidThisTurn).isSubset(of: sets[side].flatMap(\.cards)) else { return false }
        let cards = hands.flatMap { $0 } + stock + discards + sets.flatMap { $0.flatMap(\.cards) } + redThrees.flatMap { $0 }
        return cards.count == Self.deck.count && Set(cards) == Set(Self.deck)
    }
}
