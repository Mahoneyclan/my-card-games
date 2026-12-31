// The rules of Cribbage for two players: the crib, the play up to 31, counting the hands, and the race to 121.
import Foundation

struct CribbageGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        case discarding, playing, roundOver, handOver, gameOver
    }

    enum MoveError: Error { case discardNotAllowed, cardNotAllowed(Card) }

    struct PlayedCard: Codable, Equatable, Sendable {
        let seat: Int
        let card: Card
    }

    /// The latest points scored, for the message at the top.
    struct Scored: Codable, Equatable, Sendable {
        let seat: Int
        let points: [CribbagePoints]
    }

    /// One hand, or the crib, counted at the end.
    struct Count: Codable, Equatable, Sendable {
        let seat: Int
        let isCrib: Bool
        let cards: [Card]
        let points: [CribbagePoints]
    }

    static let target = 121
    static let dealtCount = 6
    static let keptCount = 4

    /// Cards still to be played.
    private(set) var hands: [[Card]]
    /// The four cards each player kept, for counting. Empty until they've put two in the crib.
    private(set) var kept: [[Card]] = [[], []]
    private(set) var crib: [Card] = []
    /// The card that will be turned up. Use `starter`, which stays hidden until it is.
    private(set) var cutCard: Card
    private(set) var dealer: Int
    private(set) var nextToPlay: Int
    /// Cards played since the count last went back to nothing.
    private(set) var round: [PlayedCard] = []
    /// Cards from earlier rounds of this hand.
    private(set) var played: [PlayedCard] = []
    /// A player who couldn't go, so the other played on.
    private(set) var passed: Int?
    private(set) var scored: Scored?
    private(set) var counts: [Count] = []
    private(set) var scores: [Int]
    /// What each player had when this hand was dealt.
    private(set) var startingScores: [Int]
    private(set) var handNumber: Int
    private(set) var phase = Phase.discarding

    init(hands: [[Card]], cutCard: Card, dealer: Int, scores: [Int] = [0, 0], handNumber: Int = 1) {
        self.hands = hands.map(\.sortedForCribbage)
        self.cutCard = cutCard
        self.dealer = dealer
        self.scores = scores
        startingScores = scores
        self.handNumber = handNumber
        nextToPlay = TwoPlayers.other(than: dealer)
    }

    /// A new game. Cutting for the first deal is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0..<TwoPlayers.count, using: &generator), scores: [0, 0], handNumber: 1, using: &generator)
    }

    private init(dealer: Int, scores: [Int], handNumber: Int, using generator: inout some RandomNumberGenerator) {
        let pack = Card.deck.shuffled(using: &generator), size = Self.dealtCount
        self.init(hands: [Array(pack[0..<size]), Array(pack[size..<size * 2])], cutCard: pack[size * 2], dealer: dealer,
                  scores: scores, handNumber: handNumber)
    }

    /// Turned up once both players have added to the crib.
    var starter: Card? { crib.count == Self.keptCount ? cutCard : nil }

    /// Whose turn it is, or nil when nobody can act. Discards are secret, so their order doesn't matter.
    var turn: Int? {
        switch phase {
        case .discarding: kept.firstIndex(of: [])
        case .playing: nextToPlay
        case .roundOver, .handOver, .gameOver: nil
        }
    }

    var total: Int { round.reduce(0) { $0 + $1.card.rank.cribbageValue } }

    func playable(by seat: Int) -> [Card] { hands[seat].filter { total + $0.rank.cribbageValue <= CribbageScore.limit } }

    var legalCards: [Card] { phase == .playing ? playable(by: nextToPlay) : [] }

    // MARK: Moves

    mutating func discard(_ cards: [Card]) throws {
        guard phase == .discarding, let turn, Set(cards).count == Self.dealtCount - Self.keptCount,
              cards.allSatisfy(hands[turn].contains) else { throw MoveError.discardNotAllowed }
        hands[turn].removeAll(where: cards.contains)
        kept[turn] = hands[turn]
        crib += cards
        guard let starter else { return }
        phase = .playing
        if starter.rank == .jack { score([.init(reason: .heels, points: 2)], for: dealer) }
    }

    mutating func play(_ card: Card) throws {
        guard legalCards.contains(card) else { throw MoveError.cardNotAllowed(card) }
        let seat = nextToPlay, other = TwoPlayers.other(than: seat)
        hands[seat].removeAll { $0 == card }
        round.append(PlayedCard(seat: seat, card: card))
        let isRoundOver = playable(by: seat).isEmpty && playable(by: other).isEmpty
        var points = CribbageScore.play(round.map(\.card))
        if isRoundOver, total < CribbageScore.limit { points.append(.init(reason: .last, points: 1)) }
        score(points, for: seat)
        guard phase != .gameOver else { return }
        if isRoundOver {
            phase = .roundOver
        } else if playable(by: other).isEmpty {
            passed = other // They say "go" and this player carries on.
        } else {
            nextToPlay = other
        }
    }

    /// Clears the table after 31 or a go. The player who didn't score the last point leads.
    mutating func startNextRound() {
        guard phase == .roundOver, let last = round.last?.seat else { return }
        played += round
        round = []
        passed = nil
        scored = nil
        guard hands.contains(where: { !$0.isEmpty }) else { return countHands() }
        let other = TwoPlayers.other(than: last)
        nextToPlay = hands[other].isEmpty ? last : other
        phase = .playing
    }

    /// The dealer counts last, then their crib. Counting stops as soon as somebody wins.
    private mutating func countHands() {
        let pone = TwoPlayers.other(than: dealer)
        for (seat, cards, isCrib) in [(pone, kept[pone], false), (dealer, kept[dealer], false), (dealer, crib.sortedForCribbage, true)] {
            let points = CribbageScore.hand(cards, starter: cutCard, isCrib: isCrib)
            counts.append(Count(seat: seat, isCrib: isCrib, cards: cards, points: points))
            score(points, for: seat)
            if phase == .gameOver { return }
        }
        phase = .handOver
    }

    private mutating func score(_ points: [CribbagePoints], for seat: Int) {
        scored = points.isEmpty ? nil : Scored(seat: seat, points: points)
        scores[seat] = min(Self.target, scores[seat] + points.total)
        if scores[seat] == Self.target { phase = .gameOver }
    }

    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        self = Self(dealer: TwoPlayers.other(than: dealer), scores: scores, handNumber: handNumber + 1, using: &generator)
    }
}

extension [Card] {
    /// Low to high, ace low, whatever the suit.
    var sortedForCribbage: [Card] {
        sortedForHand.enumerated().sorted { ($0.element.rank.cribbageOrder, $0.offset) < ($1.element.rank.cribbageOrder, $1.offset) }.map(\.element)
    }
}

extension CribbageGame {
    var kind: GameKind { .cribbage }
    var winner: Int? { phase == .gameOver ? scores.firstIndex(of: Self.target) : nil }
    var outcome: GameOutcome? { winner.map { $0 == 0 ? .won : .lost } }

    var isConsistent: Bool {
        let seats = 0..<TwoPlayers.count, cards = hands.flatMap { $0 } + (round + played).map(\.card) + crib
        guard seats.contains(dealer), seats.contains(nextToPlay), handNumber >= 1,
              [hands.count, kept.count, scores.count, startingScores.count].allSatisfy({ $0 == TwoPlayers.count }),
              scores.allSatisfy((0...Self.target).contains), scores.contains(Self.target) == (phase == .gameOver),
              cards.count == Self.dealtCount * TwoPlayers.count, Set(cards + [cutCard]).count == cards.count + 1,
              Set(cards + [cutCard]).isSubset(of: Card.deck), total <= CribbageScore.limit,
              (phase == .discarding) == (crib.count < Self.keptCount), crib.count == kept.count(where: { !$0.isEmpty }) * 2,
              (round + played).allSatisfy({ seats.contains($0.seat) }) else { return false }
        let isKeptRight = seats.allSatisfy { seat in
            kept[seat].isEmpty ? hands[seat].count == Self.dealtCount
                : Set(kept[seat]) == Set(hands[seat] + (round + played).filter { $0.seat == seat }.map(\.card))
        }
        // Somebody must be able to act, or the game would stop.
        return isKeptRight && (phase != .playing || !legalCards.isEmpty) && (phase != .roundOver || !round.isEmpty)
            && (phase != .handOver || counts.count == 3)
    }
}
