// The rules of Oh Hell (rulebook pages 114–115): dealing, bidding, legal plays, tricks and scoring.
import Foundation

struct OhHellGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        case bidding, playing, trickComplete, handOver, gameOver
    }

    enum MoveError: Error { case bidNotAllowed(Int), cardNotAllowed(Card) }

    static let seatCount = Trick.seatCount
    /// One card each in the first hand, then one more each time until the pack runs out.
    static let handCount = Card.deck.count / seatCount
    static let bonus = 10

    private(set) var hands: [[Card]]
    /// The card turned up for trumps. Nil in the last hand, when every card is dealt.
    private(set) var upcard: Card?
    private(set) var dealer: Int
    /// Also how many cards each player is dealt.
    private(set) var handNumber: Int
    /// Nil until that player has bid.
    private(set) var bids: [Int?]
    private(set) var tricksWon: [Int]
    private(set) var trick: Trick
    /// Every card from finished tricks this hand.
    private(set) var played: [Card] = []
    /// Totals from finished hands.
    private(set) var scores: [Int]
    private(set) var phase = Phase.bidding

    init(hands: [[Card]], upcard: Card?, dealer: Int, scores: [Int] = [0, 0, 0, 0]) {
        self.hands = hands.map(\.sortedForHand)
        self.upcard = upcard
        self.dealer = dealer
        self.scores = scores
        handNumber = hands[0].count
        bids = Array(repeating: nil, count: Self.seatCount)
        tricksWon = Array(repeating: 0, count: Self.seatCount)
        trick = Trick(leader: Seats.left(of: dealer))
    }

    /// A new game. The book cuts for first dealer, which is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        let dealer = Int.random(in: 0..<Self.seatCount, using: &generator)
        self.init(handNumber: 1, dealer: dealer, scores: Array(repeating: 0, count: Self.seatCount), using: &generator)
    }

    private init(handNumber: Int, dealer: Int, scores: [Int], using generator: inout some RandomNumberGenerator) {
        let pack = Card.deck.shuffled(using: &generator)
        let hands = (0..<Self.seatCount).map { Array(pack[$0 * handNumber..<($0 + 1) * handNumber]) }
        self.init(hands: hands, upcard: pack.dropFirst(handNumber * Self.seatCount).first, dealer: dealer, scores: scores)
    }

    var trumps: Suit? { upcard?.suit }

    /// Whose turn it is, or nil when nobody can act. The dealer bids first, and the player to their left leads.
    var turn: Int? {
        switch phase {
        case .bidding: (0..<Self.seatCount).map { (dealer + $0) % Self.seatCount }.first { bids[$0] == nil }
        case .playing: trick.nextSeat
        case .trickComplete, .handOver, .gameOver: nil
        }
    }

    /// Any number of tricks up to the number of cards. The book lets the bids add up to the number of tricks.
    var legalBids: ClosedRange<Int> { 0...handNumber }

    var legalCards: [Card] {
        guard phase == .playing, let turn else { return [] }
        return trick.legalCards(in: hands[turn])
    }

    var winningSeat: Int? { trick.winningCard(trumps: trumps).flatMap(trick.seat(playing:)) }

    /// What each player scores for the hand: their bid plus ten if they won exactly that many tricks, or nothing.
    /// The book leaves the score for making a bid of none open; ten is one of its suggestions.
    var handScores: [Int] {
        zip(bids, tricksWon).map { bid, won in bid == won ? won + Self.bonus : 0 }
    }

    /// Highest score wins. The book doesn't cover ties, so a tie is shared.
    var winners: [Int] {
        guard phase == .gameOver, let best = scores.max() else { return [] }
        return scores.indices.filter { scores[$0] == best }
    }

    mutating func bid(_ tricks: Int) throws {
        guard phase == .bidding, let turn, legalBids.contains(tricks) else { throw MoveError.bidNotAllowed(tricks) }
        bids[turn] = tricks
        if !bids.contains(nil) { phase = .playing }
    }

    mutating func play(_ card: Card) throws {
        guard let turn, legalCards.contains(card) else { throw MoveError.cardNotAllowed(card) }
        hands[turn].removeAll { $0 == card }
        trick.play(card)
        if trick.isComplete { phase = .trickComplete }
    }

    /// Gives a finished trick to its winner, who leads next.
    mutating func collectTrick() {
        guard phase == .trickComplete, let winner = winningSeat else { return }
        tricksWon[winner] += 1
        played += trick.cards
        trick = Trick(leader: winner)
        phase = .playing
        guard hands.allSatisfy(\.isEmpty) else { return }
        for seat in scores.indices { scores[seat] += handScores[seat] }
        phase = handNumber == Self.handCount ? .gameOver : .handOver
    }

    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        self = Self(handNumber: handNumber + 1, dealer: Seats.left(of: dealer), scores: scores, using: &generator)
    }
}

extension OhHellGame {
    var kind: GameKind { .ohHell }
    var outcome: GameOutcome? { GameOutcome(winners: winners) }

    var isConsistent: Bool {
        let seats = 0..<Self.seatCount
        guard (1...Self.handCount).contains(handNumber), seats.contains(dealer), seats.contains(trick.leader),
              trick.sittingOut == nil,
              [hands.count, bids.count, tricksWon.count, scores.count].allSatisfy({ $0 == Self.seatCount }),
              bids.allSatisfy({ $0.map(legalBids.contains) ?? true }),
              tricksWon.allSatisfy(legalBids.contains), scores.allSatisfy({ $0 >= 0 }),
              (upcard == nil) == (handNumber == Self.handCount),
              trick.cards.count <= Self.seatCount, (phase == .trickComplete) == trick.isComplete,
              (phase == .bidding) == bids.contains(nil),
              phase != .bidding || (trick.cards.isEmpty && played.isEmpty) else { return false }
        let cards = hands.flatMap { $0 } + trick.cards + played
        let known = cards + [upcard].compactMap { $0 }
        guard cards.count == handNumber * Self.seatCount, Set(known).count == known.count,
              Set(known).isSubset(of: Card.deck),
              played.count == tricksWon.reduce(0, +) * Self.seatCount else { return false }
        let sizes = Set(seats.map { hands[$0].count + (trick.card(from: $0) == nil ? 0 : 1) })
        let isFinished = phase == .handOver || phase == .gameOver
        return sizes.count == 1 && isFinished == (played.count == cards.count)
    }
}
