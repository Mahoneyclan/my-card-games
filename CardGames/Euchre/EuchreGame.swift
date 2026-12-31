// The rules of four-handed Euchre (rulebook pages 72–74): choosing trumps, playing alone, tricks and scoring.
// Seats 0 and 2 are partners against seats 1 and 3.
import Foundation

struct EuchreGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        /// Accept the suit of the turned-up card, or pass.
        case accepting
        /// Everyone passed once: name another suit, or pass.
        case naming
        /// Everyone passed twice, so the cards are dealt again.
        case allPassed
        /// The dealer has picked up the turned-up card and must throw one away.
        case dealerDiscard
        case playing, trickComplete, handOver, gameOver
    }

    enum MoveError: Error { case notAllowed(String) }

    struct HandResult: Codable, Equatable, Sendable {
        let isMade: Bool
        /// Points for each side this hand.
        let points: [Int]
    }

    static let seatCount = Trick.seatCount
    static let handSize = 5
    static let target = 5
    static let tricksToMake = 3
    static let deck: [Card] = Card.deck.filter { $0.rank >= .seven }

    private(set) var hands: [[Card]]
    private(set) var upcard: Card
    /// Undealt cards, which nobody sees.
    private(set) var stock: [Card]
    private(set) var dealer: Int
    /// Passes so far, over both rounds.
    private(set) var passes = 0
    private(set) var trumps: Suit?
    /// The player who chose trumps.
    private(set) var maker: Int?
    private(set) var isAlone = false
    /// True once the turned-up card has gone into the dealer's hand.
    private(set) var isPickedUp = false
    /// What the dealer threw away. Only they know it.
    private(set) var discarded: Card?
    private(set) var trick: Trick
    /// Every card from finished tricks this hand.
    private(set) var played: [Card] = []
    private(set) var tricksWon = [0, 0, 0, 0]
    /// Suits each player has shown they have none of.
    private(set) var voids: [Set<Suit>] = [[], [], [], []]
    /// One score for each side.
    private(set) var scores: [Int]
    private(set) var handNumber = 1
    private(set) var phase = Phase.accepting
    private(set) var result: HandResult?

    init(hands: [[Card]], upcard: Card, dealer: Int, scores: [Int] = [0, 0]) {
        self.hands = hands.map(\.sortedForHand)
        self.upcard = upcard
        let used = hands.joined() + [upcard]
        stock = Self.deck.filter { !used.contains($0) }
        self.dealer = dealer
        self.scores = scores
        trick = Trick(leader: Seats.left(of: dealer))
    }

    /// A new game. The book draws for first dealer, which is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0..<Self.seatCount, using: &generator), scores: [0, 0], using: &generator)
    }

    private init(dealer: Int, scores: [Int], using generator: inout some RandomNumberGenerator) {
        let cards = Self.deck.shuffled(using: &generator)
        let hands = (0..<Self.seatCount).map { Array(cards.dropFirst($0 * Self.handSize).prefix(Self.handSize)) }
        self.init(hands: hands, upcard: cards[Self.seatCount * Self.handSize], dealer: dealer, scores: scores)
    }

    // MARK: Choosing trumps

    /// The suits the player may choose now. A suit everyone refused can't be named afterwards.
    var choosableSuits: [Suit] {
        switch phase {
        case .accepting: Suit.allCases.filter { $0 == upcard.suit }
        case .naming: Suit.allCases.filter { $0 != upcard.suit }
        default: []
        }
    }

    /// Whether this player has passed in the current round.
    func hasPassed(_ seat: Int) -> Bool {
        guard phase == .accepting || phase == .naming else { return false }
        let order = (seat - Seats.left(of: dealer) + Self.seatCount) % Self.seatCount
        return order < passes % Self.seatCount
    }

    mutating func pass() throws {
        guard phase == .accepting || phase == .naming else { throw MoveError.notAllowed("pass") }
        passes += 1
        if passes == Self.seatCount { phase = .naming }
        if passes == Self.seatCount * 2 { phase = .allPassed }
    }

    /// Accepts the turned-up suit or names another. The dealer picks up an accepted card, unless they're sitting out.
    mutating func choose(_ suit: Suit, alone: Bool) throws {
        guard let seat = turn, choosableSuits.contains(suit) else { throw MoveError.notAllowed("choose \(suit)") }
        let isAccepted = phase == .accepting
        trumps = suit
        maker = seat
        isAlone = alone
        if isAccepted, sittingOut != dealer {
            hands[dealer].append(upcard)
            isPickedUp = true
            hands = hands.map { $0.sorted(for: Strain(suit)) }
            phase = .dealerDiscard
        } else {
            startPlay()
        }
    }

    mutating func discard(_ card: Card) throws {
        guard phase == .dealerDiscard, hands[dealer].contains(card) else { throw MoveError.notAllowed("discard \(card)") }
        hands[dealer].removeAll { $0 == card }
        discarded = card
        startPlay()
    }

    private mutating func startPlay() {
        if let trumps { hands = hands.map { $0.sorted(for: Strain(trumps)) } }
        let first = Seats.left(of: dealer)
        trick = Trick(leader: first == sittingOut ? Seats.left(of: first) : first, sittingOut: sittingOut)
        phase = .playing
    }

    /// The partner of someone playing alone.
    var sittingOut: Int? { isAlone ? maker.map(Seats.partner) : nil }

    // MARK: Playing

    /// Whose turn it is, or nil when nobody can act.
    var turn: Int? {
        switch phase {
        case .accepting, .naming: (dealer + 1 + passes) % Self.seatCount
        case .dealerDiscard: dealer
        case .playing: trick.nextSeat
        case .allPassed, .trickComplete, .handOver, .gameOver: nil
        }
    }

    var table: TrumpTrick? { trumps.map { TrumpTrick(trick: trick, strain: Strain($0)) } }

    var legalCards: [Card] {
        guard phase == .playing, let table else { return [] }
        return table.legalCards(in: hands[trick.nextSeat])
    }

    mutating func play(_ card: Card) throws {
        let seat = trick.nextSeat
        guard let table, legalCards.contains(card) else { throw MoveError.notAllowed("play \(card)") }
        if let led = table.ledSuit, table.strain.suit(of: card) != led { voids[seat].insert(led) }
        hands[seat].removeAll { $0 == card }
        trick.play(card)
        if trick.isComplete { phase = .trickComplete }
    }

    /// Gives a finished trick to its winner, who leads next.
    mutating func collectTrick() {
        guard phase == .trickComplete, let winner = table?.winningSeat else { return }
        tricksWon[winner] += 1
        played += trick.cards
        trick = Trick(leader: winner, sittingOut: sittingOut)
        phase = .playing
        if tricksWon.reduce(0, +) == Self.handSize { finishHand() }
    }

    func tricks(forSide side: Int) -> Int { tricksWon[side] + tricksWon[Seats.partner(of: side)] }

    // MARK: Scoring

    private mutating func finishHand() {
        guard let maker else { return }
        let side = Seats.side(of: maker)
        let won = tricks(forSide: side)
        var points = [0, 0]
        switch won {
        case Self.handSize: points[side] = isAlone ? 4 : 2
        case Self.tricksToMake...: points[side] = 1
        default: points[1 - side] = 2
        }
        result = HandResult(isMade: won >= Self.tricksToMake, points: points)
        scores = zip(scores, points).map(+)
        phase = scores.contains { $0 >= Self.target } ? .gameOver : .handOver
    }

    /// The side that reached 5. Only one side scores each hand, so they can't both get there at once.
    var winningSide: Int? { phase == .gameOver ? scores.firstIndex { $0 >= Self.target } : nil }

    /// Deals again after a finished hand, or when everyone passed. The deal moves to the left.
    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver || phase == .allPassed else { return }
        var next = EuchreGame(dealer: Seats.left(of: dealer), scores: scores, using: &generator)
        next.handNumber = handNumber + (phase == .handOver ? 1 : 0)
        self = next
    }
}

extension EuchreGame {
    var kind: GameKind { .euchre }
    var outcome: GameOutcome? { winningSide.map { $0 == 0 ? .won : .lost } }

    var isConsistent: Bool {
        let seats = 0..<Self.seatCount
        let isChoosing = [.accepting, .naming, .allPassed].contains(phase)
        guard hands.count == Self.seatCount, tricksWon.count == Self.seatCount, voids.count == Self.seatCount,
              scores.count == 2, seats.contains(dealer), seats.contains(trick.leader),
              maker.map(seats.contains) != false, (maker == nil) == isChoosing, (trumps == nil) == isChoosing,
              (0...Self.seatCount * 2).contains(passes), isChoosing || trick.sittingOut == sittingOut || phase == .dealerDiscard,
              (phase == .trickComplete) == trick.isComplete,
              (result != nil) == (phase == .handOver || phase == .gameOver) else { return false }
        let turnedDown = isPickedUp ? [discarded].compactMap { $0 } : [upcard]
        let cards = hands.flatMap { $0 } + trick.cards + played + stock + turnedDown
        guard cards.count == Self.deck.count, Set(cards) == Set(Self.deck) else { return false }
        let tricksLeft = Self.handSize - tricksWon.reduce(0, +)
        return seats.allSatisfy { seat in
            let held = hands[seat].count + (trick.card(from: seat) == nil ? 0 : 1)
            if seat == sittingOut { return held == Self.handSize }
            return held == tricksLeft + (phase == .dealerDiscard && seat == dealer ? 1 : 0)
        }
    }

    var turnView: TrumpTurnView? {
        guard phase == .playing, let seat = turn, let table, let maker else { return nil }
        // Only the dealer knows what they threw away, but everyone sees a card that was turned down.
        let known = hands[seat] + trick.cards + played + (isPickedUp ? [] : [upcard])
            + (seat == dealer ? [discarded].compactMap { $0 } : [])
        return TrumpTurnView(seat: seat, hand: hands[seat], table: table,
                             unseen: Self.deck.filter { !known.contains($0) }, voids: voids, maker: maker)
    }
}
