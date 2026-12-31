// The rules of Hearts (rulebook pages 88–89): dealing, legal plays, tricks and scoring.
// One owner's rule isn't in the book's basic game: take every penalty card and the others score instead.
import Foundation

/// Raw values are used in saved games, so they must never change.
enum HeartsVariant: String, Codable, CaseIterable, Sendable {
    case basic, blackLady

    func penalty(for card: Card) -> Int {
        if card.suit == .hearts { return 1 }
        if self == .blackLady, card == Self.blackLadyCard { return 13 }
        return 0
    }

    var penaltyCards: Set<Card> { Set(Card.deck.filter { penalty(for: $0) > 0 }) }

    /// Every penalty point in one hand: 13, or 26 with the queen of spades.
    var pointsPerHand: Int { penaltyCards.reduce(0) { $0 + penalty(for: $1) } }

    static let blackLadyCard = Card(rank: .queen, suit: .spades)
}

struct HeartsGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        case playing, trickComplete, handOver, gameOver
    }

    enum PlayError: Error { case notAllowed(Card) }

    static let seatCount = Trick.seatCount
    static let targetScore = 50

    let variant: HeartsVariant
    private(set) var hands: [[Card]]
    private(set) var trick: Trick
    /// Every card from finished tricks this hand.
    private(set) var collected: [Card] = []
    /// Penalty points in the tricks each player has taken this hand.
    private(set) var handPenalties: [Int]
    /// Totals from finished hands.
    private(set) var scores: [Int]
    private(set) var dealer: Int
    private(set) var handNumber = 1
    private(set) var phase = Phase.playing

    init(variant: HeartsVariant, hands: [[Card]], dealer: Int, scores: [Int] = [0, 0, 0, 0]) {
        self.variant = variant
        self.hands = hands.map(\.sortedForHand)
        self.dealer = dealer
        self.scores = scores
        trick = Trick(leader: Self.left(of: dealer))
        handPenalties = Array(repeating: 0, count: Self.seatCount)
    }

    /// A new game. The book cuts for first dealer, which is simply a random choice.
    init(variant: HeartsVariant, using generator: inout some RandomNumberGenerator) {
        let dealer = Int.random(in: 0..<Self.seatCount, using: &generator)
        self.init(variant: variant, hands: Self.deal(from: dealer, using: &generator), dealer: dealer)
    }

    /// Whose turn it is, or nil when nobody can play.
    var turn: Int? { phase == .playing ? trick.nextSeat : nil }

    var legalCards: [Card] {
        guard let turn else { return [] }
        return trick.legalCards(in: hands[turn])
    }

    /// Lowest score wins. The book doesn't cover ties, so a tie is shared.
    var winners: [Int] {
        guard phase == .gameOver, let best = scores.min() else { return [] }
        return scores.indices.filter { scores[$0] == best }
    }

    /// The player who took every penalty card this hand, if anyone did.
    var sweeper: Int? { handPenalties.firstIndex(of: variant.pointsPerHand) }

    /// What each player scores for the hand. Taking everything scores nothing, and everyone else gets the lot.
    var handScores: [Int] {
        guard let sweeper else { return handPenalties }
        return handPenalties.indices.map { $0 == sweeper ? 0 : variant.pointsPerHand }
    }

    mutating func play(_ card: Card) throws {
        guard let turn, legalCards.contains(card) else { throw PlayError.notAllowed(card) }
        hands[turn].removeAll { $0 == card }
        trick.play(card)
        if trick.isComplete { phase = .trickComplete }
    }

    /// Gives a finished trick to its winner, who leads next. The hand ends once every penalty card is out.
    mutating func collectTrick() {
        guard phase == .trickComplete, let winner = trick.winningSeat else { return }
        handPenalties[winner] += trick.cards.reduce(0) { $0 + variant.penalty(for: $1) }
        collected += trick.cards
        trick = Trick(leader: winner)
        phase = .playing
        if variant.penaltyCards.isSubset(of: collected) { finishHand() }
    }

    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        dealer = Self.left(of: dealer)
        hands = Self.deal(from: dealer, using: &generator)
        trick = Trick(leader: Self.left(of: dealer))
        collected = []
        handPenalties = Array(repeating: 0, count: Self.seatCount)
        handNumber += 1
        phase = .playing
    }

    private mutating func finishHand() {
        for seat in scores.indices { scores[seat] += handScores[seat] }
        phase = scores.contains { $0 >= Self.targetScore } ? .gameOver : .handOver
    }

    private static func left(of seat: Int) -> Int { (seat + 1) % seatCount }

    private static func deal(from dealer: Int, using generator: inout some RandomNumberGenerator) -> [[Card]] {
        var hands = Array(repeating: [Card](), count: seatCount)
        var seat = left(of: dealer)
        for card in Card.deck.shuffled(using: &generator) {
            hands[seat].append(card)
            seat = left(of: seat)
        }
        return hands.map(\.sortedForHand)
    }
}

extension HeartsGame {
    var kind: GameKind { variant == .basic ? .hearts : .blackLady }
    var outcome: GameOutcome? { GameOutcome(winners: winners) }

    var isConsistent: Bool {
        let seats = 0..<Self.seatCount
        guard hands.count == Self.seatCount, scores.count == Self.seatCount,
              handPenalties.count == Self.seatCount, seats.contains(dealer), seats.contains(trick.leader),
              trick.cards.count <= Self.seatCount,
              (phase == .trickComplete) == trick.isComplete else { return false }
        let cards = hands.flatMap { $0 } + trick.cards + collected
        guard cards.count == Card.deck.count, Set(cards).count == cards.count else { return false }
        let sizes = Set(seats.map { hands[$0].count + (trick.card(from: $0) == nil ? 0 : 1) })
        return sizes.count == 1 && (phase != .playing || !legalCards.isEmpty)
    }
}
