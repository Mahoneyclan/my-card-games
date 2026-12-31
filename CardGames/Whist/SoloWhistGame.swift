// The rules of Solo Whist (rulebook pages 154–156): dealing, bidding, tricks and scoring. Everyone scores for themselves.
import Foundation

struct SoloWhistGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        case bidding, allPassed, choosingTrumps, playing, trickComplete, handOver, gameOver
    }

    enum MoveError: Error { case cardNotAllowed(Card), trumpsNotAllowed(Suit) }

    struct HandResult: Codable, Equatable, Sendable {
        let isMade: Bool
        /// What each player gains or loses. Always adds up to nothing.
        let points: [Int]
    }

    static let seatCount = Trick.seatCount
    static let handSize = Card.deck.count / seatCount
    /// The book doesn't say when a game ends. Eight hands is two deals each.
    static let handCount = 8

    private(set) var hands: [[Card]]
    /// The dealer's last card, turned face up. It's part of their hand, and its suit is trumps for some bids.
    private(set) var upcard: Card
    private(set) var dealer: Int
    private(set) var auction: SoloAuction
    /// Named by the bidder in abondance.
    private(set) var namedTrumps: Suit?
    private(set) var trick: Trick
    /// Every card from finished tricks this hand.
    private(set) var played: [Card] = []
    private(set) var tricksWon = [0, 0, 0, 0]
    /// Suits each player has shown they have none of.
    private(set) var voids: [Set<Suit>] = [[], [], [], []]
    /// Totals from finished hands. They can go below nothing.
    private(set) var scores: [Int]
    /// Counts only hands that were played.
    private(set) var handNumber: Int
    private(set) var phase = Phase.bidding
    private(set) var result: HandResult?

    init(hands: [[Card]], upcard: Card, dealer: Int, scores: [Int] = [0, 0, 0, 0], handNumber: Int = 1) {
        self.hands = hands.map(\.sortedForHand)
        self.upcard = upcard
        self.dealer = dealer
        self.scores = scores
        self.handNumber = handNumber
        auction = SoloAuction(opener: Seats.left(of: dealer))
        trick = Trick(leader: Seats.left(of: dealer))
    }

    /// A new game. The book cuts for first dealer, which is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0..<Self.seatCount, using: &generator), scores: [0, 0, 0, 0], handNumber: 1, using: &generator)
    }

    private init(dealer: Int, scores: [Int], handNumber: Int, using generator: inout some RandomNumberGenerator) {
        let (hands, upcard) = WhistGame.deal(to: dealer, using: &generator)
        self.init(hands: hands, upcard: upcard, dealer: dealer, scores: scores, handNumber: handNumber)
    }

    // MARK: Bidding

    var contract: SoloAuction.Contract? { auction.contract }

    mutating func call(_ bid: SoloBid?) throws { try add(SoloAuction.Call(seat: auction.turn ?? 0, bid: bid)) }
    mutating func accept() throws { try add(SoloAuction.Call(seat: auction.turn ?? 0, isAcceptance: true)) }

    private mutating func add(_ call: SoloAuction.Call) throws {
        try auction.add(call)
        guard auction.turn == nil else { return }
        guard let contract else { phase = .allPassed; return }
        switch contract.bid {
        case .abondance: phase = .choosingTrumps
        case .abondanceDeclaree:
            trick = Trick(leader: contract.bidder)
            phase = .playing
        case .proposal, .solo, .misere, .royalAbondance, .misereOuverte: phase = .playing
        }
    }

    mutating func nameTrumps(_ suit: Suit) throws {
        guard phase == .choosingTrumps else { throw MoveError.trumpsNotAllowed(suit) }
        namedTrumps = suit
        phase = .playing
    }

    /// Nil until they're settled.
    var trumps: Strain? {
        guard let contract else { return nil }
        switch contract.bid {
        case .proposal, .solo, .royalAbondance: return upcard.suit.map(Strain.init)
        case .abondance: return namedTrumps.map(Strain.init)
        case .misere, .misereOuverte, .abondanceDeclaree: return .noTrumps
        }
    }

    // MARK: Playing

    /// Whose turn it is, or nil when nobody can act.
    var turn: Int? {
        switch phase {
        case .bidding: auction.turn
        case .choosingTrumps: contract?.bidder
        case .playing: trick.nextSeat
        case .allPassed, .trickComplete, .handOver, .gameOver: nil
        }
    }

    var table: TrumpTrick? { trumps.map { TrumpTrick(trick: trick, strain: $0, hasBowers: false) } }

    var legalCards: [Card] {
        guard phase == .playing, let turn, let table else { return [] }
        return table.legalCards(in: hands[turn])
    }

    /// In misère ouverte the bidder's cards are face up after the first trick.
    var faceUpSeat: Int? {
        guard let contract, contract.bid == .misereOuverte, !played.isEmpty else { return nil }
        return contract.bidder
    }

    mutating func play(_ card: Card) throws {
        guard let turn, legalCards.contains(card) else { throw MoveError.cardNotAllowed(card) }
        if let led = trick.ledSuit, card.suit != led { voids[turn].insert(led) }
        hands[turn].removeAll { $0 == card }
        trick.play(card)
        if trick.isComplete { phase = .trickComplete }
    }

    /// Gives a finished trick to its winner, who leads next.
    mutating func collectTrick() {
        guard phase == .trickComplete, let winner = table?.winningSeat else { return }
        tricksWon[winner] += 1
        played += trick.cards
        trick = Trick(leader: winner)
        phase = .playing
        if isDecided { finishHand() }
    }

    /// Tricks won by the bidder, with their partner's in a proposal.
    var biddersTricks: Int { contract?.bidders.reduce(0) { $0 + tricksWon[$1] } ?? 0 }

    /// The hand stops early once nothing more can change: a misère bidder wins a trick, or an abondance déclarée loses one.
    private var isDecided: Bool {
        guard let contract else { return false }
        if hands.allSatisfy(\.isEmpty) { return true }
        if contract.bid.isMisere { return biddersTricks > 0 }
        return contract.bid == .abondanceDeclaree && biddersTricks < tricksWon.reduce(0, +)
    }

    // MARK: Scoring

    private mutating func finishHand() {
        guard let contract else { return }
        let bid = contract.bid, extra = biddersTricks - bid.target
        let isMade = bid.isMisere ? extra == 0 : extra >= 0
        let payment = (bid.points + (bid.countsExtraTricks ? abs(extra) : 0)) * (isMade ? 1 : -1)
        // Partners collect from one opponent each. A lone bidder collects from all three.
        let share = contract.partner == nil ? Self.seatCount - 1 : 1
        let points = scores.indices.map { contract.bidders.contains($0) ? payment * share : -payment }
        result = HandResult(isMade: isMade, points: points)
        scores = zip(scores, points).map(+)
        phase = handNumber == Self.handCount ? .gameOver : .handOver
    }

    /// Highest score wins. The book doesn't cover ties, so a tie is shared.
    var winners: [Int] {
        guard phase == .gameOver, let best = scores.max() else { return [] }
        return scores.indices.filter { scores[$0] == best }
    }

    /// The deal moves to the left, whether the last hand was played or thrown in.
    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver || phase == .allPassed else { return }
        self = Self(dealer: Seats.left(of: dealer), scores: scores, handNumber: phase == .handOver ? handNumber + 1 : handNumber,
                    using: &generator)
    }
}

extension SoloWhistGame {
    var kind: GameKind { .soloWhist }
    var outcome: GameOutcome? { GameOutcome(winners: winners) }

    var isConsistent: Bool {
        let seats = 0..<Self.seatCount
        let isFinished = phase == .handOver || phase == .gameOver
        let isBeforePlay = phase == .bidding || phase == .allPassed || phase == .choosingTrumps
        guard seats.contains(dealer), seats.contains(trick.leader), trick.sittingOut == nil,
              [hands.count, tricksWon.count, voids.count, scores.count].allSatisfy({ $0 == Self.seatCount }),
              tricksWon.allSatisfy({ $0 >= 0 }), scores.reduce(0, +) == 0, (1...Self.handCount).contains(handNumber),
              auction.opener == Seats.left(of: dealer), auction.isConsistent,
              (phase == .bidding) == (auction.turn != nil),
              phase == .bidding || (phase == .allPassed) == (contract == nil),
              (trumps == nil) == isBeforePlay, (result != nil) == isFinished, result.map({ $0.points.count == Self.seatCount }) ?? true,
              isFinished == isDecided || phase == .trickComplete, phase != .gameOver || handNumber == Self.handCount,
              phase != .handOver || handNumber < Self.handCount,
              (phase == .trickComplete) == trick.isComplete,
              !isBeforePlay || (trick.cards.isEmpty && played.isEmpty) else { return false }
        let cards = hands.flatMap { $0 } + trick.cards + played
        guard cards.count == Card.deck.count, Set(cards) == Set(Card.deck), Card.deck.contains(upcard),
              played.count == tricksWon.reduce(0, +) * Self.seatCount else { return false }
        return Set(seats.map { hands[$0].count + (trick.card(from: $0) == nil ? 0 : 1) }).count == 1
    }
}
