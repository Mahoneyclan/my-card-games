// The rules of four-handed Five Hundred (rulebook pages 76–78): bidding, the widow, tricks and scoring.
// Seats 0 and 2 are partners against seats 1 and 3.
import Foundation

struct FiveHundredGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        case bidding
        /// Everyone passed, so the cards are dealt again.
        case allPassed
        /// The winning bidder has picked up the widow and must discard three.
        case widow
        case playing, trickComplete, handOver, gameOver
    }

    enum MoveError: Error { case notAllowed(String) }

    /// One turn in the bidding. A nil bid is a pass.
    struct Call: Codable, Equatable, Sendable {
        let seat: Int
        let bid: Bid?
    }

    struct HandResult: Codable, Equatable, Sendable {
        let isMade: Bool
        /// Points for each side this hand.
        let points: [Int]
    }

    static let seatCount = Trick.seatCount
    static let handSize = 10
    static let widowSize = 3
    static let target = 500
    static let pointsPerTrick = 10
    static let slamPoints = 250

    /// 43 cards: everything from the fives up, one red four, one black four and the joker.
    static let deck: [Card] = Card.deck.filter {
        $0.rank >= .five || $0.rank == .four && ($0.suit == .hearts || $0.suit == .spades)
    } + [.joker]

    private(set) var hands: [[Card]]
    /// The three extra cards. Kept after they're picked up, so they can be shown.
    private(set) var widow: [Card]
    /// What the winning bidder threw away. Only they know these.
    private(set) var discarded: [Card] = []
    private(set) var dealer: Int
    private(set) var calls: [Call] = []
    private(set) var trick: Trick
    /// Every card from finished tricks this hand.
    private(set) var played: [Card] = []
    private(set) var tricksWon = [0, 0, 0, 0]
    /// Suits each player has shown they have none of.
    private(set) var voids: [Set<Suit>] = [[], [], [], []]
    /// The suit named for a joker that was led in no trumps.
    private(set) var jokerSuit: Suit?
    /// One score for each side.
    private(set) var scores: [Int]
    private(set) var handNumber = 1
    private(set) var phase = Phase.bidding
    private(set) var result: HandResult?

    init(hands: [[Card]], widow: [Card], dealer: Int, scores: [Int] = [0, 0]) {
        self.hands = hands.map(\.sortedForHand)
        self.widow = widow
        self.dealer = dealer
        self.scores = scores
        trick = Trick(leader: Self.left(of: dealer))
    }

    /// A new game. The book cuts for first dealer, which is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0..<Self.seatCount, using: &generator), scores: [0, 0], using: &generator)
    }

    private init(dealer: Int, scores: [Int], using generator: inout some RandomNumberGenerator) {
        let cards = Self.deck.shuffled(using: &generator)
        let hands = (0..<Self.seatCount).map { Array(cards.dropFirst($0 * Self.handSize).prefix(Self.handSize)) }
        self.init(hands: hands, widow: cards.suffix(Self.widowSize), dealer: dealer, scores: scores)
    }

    static func left(of seat: Int) -> Int { Seats.left(of: seat) }
    static func partner(of seat: Int) -> Int { Seats.partner(of: seat) }
    static func side(of seat: Int) -> Int { Seats.side(of: seat) }

    // MARK: Bidding

    /// The highest bid so far; once bidding ends, the contract.
    var highCall: (seat: Int, bid: Bid)? {
        calls.last { $0.bid != nil }.flatMap { call in call.bid.map { (call.seat, $0) } }
    }
    var contract: Bid? { [.bidding, .allPassed].contains(phase) ? nil : highCall?.bid }
    var bidder: Int? { [.bidding, .allPassed].contains(phase) ? nil : highCall?.seat }

    var legalBids: [Bid] {
        guard phase == .bidding else { return [] }
        guard let high = highCall?.bid else { return Bid.all }
        return Bid.all.filter { $0 > high }
    }

    func hasPassed(_ seat: Int) -> Bool { calls.contains { $0.seat == seat && $0.bid == nil } }

    /// Makes a bid, or passes when it's nil. A player who has passed can't bid again.
    mutating func call(_ bid: Bid?) throws {
        guard phase == .bidding, let seat = turn, bid.map(legalBids.contains) != false else {
            throw MoveError.notAllowed("bid")
        }
        calls.append(Call(seat: seat, bid: bid))
        let stillIn = (0..<Self.seatCount).filter { !hasPassed($0) }
        if stillIn.isEmpty {
            phase = .allPassed
        } else if let high = highCall, stillIn == [high.seat] || legalBids.isEmpty {
            hands[high.seat] = (hands[high.seat] + widow).sortedForHand
            phase = .widow
        }
    }

    mutating func discard(_ cards: [Card]) throws {
        guard phase == .widow, let bidder, let contract, Set(cards).count == Self.widowSize,
              cards.count == Self.widowSize, Set(cards).isSubset(of: hands[bidder]) else {
            throw MoveError.notAllowed("discard \(cards)")
        }
        hands[bidder].removeAll(where: cards.contains)
        discarded = cards
        hands = hands.map { $0.sorted(for: contract.strain) }
        trick = Trick(leader: bidder)
        phase = .playing
    }

    // MARK: Playing

    /// Whose turn it is, or nil when nobody can act.
    var turn: Int? {
        switch phase {
        case .bidding:
            var seat = calls.last.map { Self.left(of: $0.seat) } ?? Self.left(of: dealer)
            while hasPassed(seat) { seat = Self.left(of: seat) } // Ends: bidding stops once everyone has passed.
            return seat
        case .widow: return bidder
        case .playing: return trick.nextSeat
        case .allPassed, .trickComplete, .handOver, .gameOver: return nil
        }
    }

    var table: FiveHundredTrick? { contract.map { FiveHundredTrick(trick: trick, strain: $0.strain, jokerSuit: jokerSuit) } }

    var legalCards: [Card] {
        guard phase == .playing, let table else { return [] }
        return table.legalCards(in: hands[trick.nextSeat])
    }

    /// The suits a joker led in no trumps may stand for: not one the player has shown they're out of.
    var jokerSuits: [Suit] {
        guard phase == .playing, trick.cards.isEmpty, contract?.strain == .noTrumps,
              hands[trick.nextSeat].contains(.joker) else { return [] }
        let open = Suit.allCases.filter { !voids[trick.nextSeat].contains($0) }
        return open.isEmpty ? Suit.allCases : open // Out of everything: the joker still has to be playable.
    }

    /// `jokerSuit` is needed only when leading the joker in no trumps.
    mutating func play(_ card: Card, jokerSuit named: Suit? = nil) throws {
        let seat = trick.nextSeat
        guard let table, legalCards.contains(card) else { throw MoveError.notAllowed("play \(card)") }
        if card == .joker, !jokerSuits.isEmpty {
            guard let named, jokerSuits.contains(named) else { throw MoveError.notAllowed("lead the joker as that suit") }
            jokerSuit = named
        }
        if let led = table.ledSuit, card != .joker, table.strain.suit(of: card) != led { voids[seat].insert(led) }
        hands[seat].removeAll { $0 == card }
        trick.play(card)
        if trick.isComplete { phase = .trickComplete }
    }

    /// Gives a finished trick to its winner, who leads next.
    mutating func collectTrick() {
        guard phase == .trickComplete, let winner = table?.winningSeat else { return }
        tricksWon[winner] += 1
        played += trick.cards
        trick = Trick(leader: winner)
        jokerSuit = nil
        phase = .playing
        if hands.allSatisfy(\.isEmpty) { finishHand() }
    }

    func tricks(forSide side: Int) -> Int { tricksWon[side] + tricksWon[Self.partner(of: side)] }

    // MARK: Scoring

    private mutating func finishHand() {
        guard let bidder, let contract else { return }
        let side = Self.side(of: bidder), other = 1 - side
        let won = tricks(forSide: side)
        let isMade = won >= contract.tricks
        var points = [0, 0]
        points[side] = isMade ? contract.value : -contract.value
        if won == Self.handSize { points[side] = max(contract.value, Self.slamPoints) }
        points[other] = tricks(forSide: other) * Self.pointsPerTrick
        result = HandResult(isMade: isMade, points: points)
        scores = zip(scores, points).map(+)
        phase = scores.contains { $0 >= Self.target } ? .gameOver : .handOver
    }

    /// The side that reached 500. If both did on the same hand, the side that bid wins.
    var winningSide: Int? {
        guard phase == .gameOver, let bidder else { return nil }
        let side = Self.side(of: bidder)
        return scores[side] >= Self.target ? side : 1 - side
    }

    /// Deals again after a finished hand, or when everyone passed. The deal moves to the left.
    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver || phase == .allPassed else { return }
        var next = FiveHundredGame(dealer: Self.left(of: dealer), scores: scores, using: &generator)
        next.handNumber = handNumber + (phase == .handOver ? 1 : 0)
        self = next
    }
}

extension FiveHundredGame {
    var kind: GameKind { .fiveHundred }
    var outcome: GameOutcome? { winningSide.map { $0 == 0 ? .won : .lost } }

    var isConsistent: Bool {
        let seats = 0..<Self.seatCount
        guard hands.count == Self.seatCount, tricksWon.count == Self.seatCount, voids.count == Self.seatCount,
              scores.count == 2, widow.count == Self.widowSize, seats.contains(dealer), seats.contains(trick.leader),
              calls.allSatisfy({ seats.contains($0.seat) }), trick.cards.count <= Self.seatCount,
              (phase == .trickComplete) == trick.isComplete,
              (result != nil) == (phase == .handOver || phase == .gameOver) else { return false }
        let isBidding = phase == .bidding || phase == .allPassed
        guard isBidding || highCall != nil, phase != .bidding || !seats.allSatisfy(hasPassed) else { return false }
        let cards = hands.flatMap { $0 } + trick.cards + played + (isBidding ? widow : discarded)
        guard cards.count == Self.deck.count, Set(cards) == Set(Self.deck) else { return false }
        let sizes = seats.map { hands[$0].count + (trick.card(from: $0) == nil ? 0 : 1) }
        if phase == .widow { return seats.allSatisfy { sizes[$0] == Self.handSize + ($0 == bidder ? Self.widowSize : 0) } }
        return Set(sizes).count == 1 && (phase != .playing || !legalCards.isEmpty)
    }
}

extension FiveHundredGame {
    var turnView: TrumpTurnView? {
        guard phase == .playing, let seat = turn, let table, let bidder else { return nil }
        // Only the bidder knows what they threw away.
        let known = hands[seat] + trick.cards + played + (seat == bidder ? discarded : [])
        return TrumpTurnView(seat: seat, hand: hands[seat], table: table,
                                   unseen: Self.deck.filter { !known.contains($0) }, voids: voids, maker: bidder,
                                   jokerSuits: jokerSuits)
    }
}
