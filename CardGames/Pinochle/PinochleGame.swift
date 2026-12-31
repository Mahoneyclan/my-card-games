// The rules of Pinochle for two players (rulebook pages 116–120): tricks, melds, drawing, the play-out and scoring.
import Foundation

struct PinochleGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        /// `melding` is the winner's chance to claim a meld before both players draw.
        case playing, trickComplete, melding, handOver, gameOver
    }

    enum MoveError: Error { case cardNotAllowed(Card), meldNotAllowed(PinochleMeld), nineNotAllowed }

    struct HandResult: Codable, Equatable, Sendable {
        let meldPoints: [Int]
        /// Rounded to tens, with ten for the last trick.
        let trickPoints: [Int]
    }

    static let handSize = 12
    static let firstTarget = 1000
    static let extraTarget = 250
    static let ninePoints = 10
    static let lastTrickPoints = 10
    /// Two of each card from nine up. `copy` tells the two apart.
    static let deck: [Card] = (0...1).flatMap { copy in
        Suit.allCases.flatMap { suit in [Rank.nine, .ten, .jack, .queen, .king, .ace].map { Card(rank: $0, suit: suit, copy: copy) } }
    }

    private(set) var hands: [[Card]]
    /// Face down, last one drawn first. The turned-up card is drawn after them all.
    private(set) var stock: [Card]
    /// Nil once it's been drawn.
    private(set) var upcard: Card?
    let trumps: Suit
    private(set) var dealer: Int
    private(set) var leader: Int
    /// The leader's card, then the other player's.
    private(set) var trick: [Card] = []
    private(set) var taken: [[Card]] = [[], []]
    private(set) var melds: [[PinochleMeld]] = [[], []]
    /// Nines of trumps already shown for points.
    private(set) var shownNines: Set<Card> = []
    /// True once this turn's one meld has been claimed.
    private(set) var hasMelded = false
    /// Points from melds and nines this hand.
    private(set) var meldPoints: [Int]
    private(set) var scores: [Int]
    private(set) var target: Int
    private(set) var handNumber: Int
    private(set) var phase = Phase.playing
    private(set) var result: HandResult?

    init(hands: [[Card]], stock: [Card], upcard: Card, dealer: Int, scores: [Int] = [0, 0], target: Int = firstTarget, handNumber: Int = 1) {
        trumps = upcard.suit ?? .spades // Every card in this pack has a suit.
        self.hands = hands.map { [trumps] in $0.sortedForPinochle(trumps: trumps) }
        self.stock = stock
        self.upcard = upcard
        self.dealer = dealer
        self.scores = scores
        self.target = target
        self.handNumber = handNumber
        leader = TwoPlayers.other(than: dealer)
        meldPoints = (0..<TwoPlayers.count).map { $0 == dealer && upcard.rank == .nine ? Self.ninePoints : 0 }
    }

    /// A new game. Cutting for the first deal is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0..<TwoPlayers.count, using: &generator), scores: [0, 0], target: Self.firstTarget, handNumber: 1,
                  using: &generator)
    }

    private init(dealer: Int, scores: [Int], target: Int, handNumber: Int, using generator: inout some RandomNumberGenerator) {
        let pack = Self.deck.shuffled(using: &generator), size = Self.handSize
        self.init(hands: [Array(pack[0..<size]), Array(pack[size..<size * 2])], stock: Array(pack[(size * 2 + 1)...]), upcard: pack[size * 2],
                  dealer: dealer, scores: scores, target: target, handNumber: handNumber)
    }

    /// The second stage: nothing left to draw, no more melds, and stricter rules for the tricks.
    var isPlayOut: Bool { upcard == nil }

    /// Whose turn it is, or nil when nobody can act.
    var turn: Int? {
        switch phase {
        case .playing: trick.isEmpty ? leader : TwoPlayers.other(than: leader)
        case .melding: leader
        case .trickComplete, .handOver, .gameOver: nil
        }
    }

    // MARK: Tricks

    /// Anything goes until the stock runs out. Then follow suit if you can, and beat a trump that was led if you can.
    var legalCards: [Card] {
        guard phase == .playing, let turn else { return [] }
        let hand = hands[turn]
        guard isPlayOut, let led = trick.first else { return hand }
        let following = hand.filter { $0.suit == led.suit }
        guard !following.isEmpty else { return hand }
        let higher = following.filter { beats($0, led) }
        return led.suit == trumps && !higher.isEmpty ? higher : following
    }

    /// Whether the second card wins. Of two identical cards, the first one played does.
    func beats(_ second: Card, _ first: Card) -> Bool {
        second.suit == first.suit ? second.rank.pinochleStrength > first.rank.pinochleStrength : second.suit == trumps
    }

    var trickWinner: Int? {
        guard trick.count == TwoPlayers.count else { return nil }
        return beats(trick[1], trick[0]) ? TwoPlayers.other(than: leader) : leader
    }

    mutating func play(_ card: Card) throws {
        guard let turn, legalCards.contains(card) else { throw MoveError.cardNotAllowed(card) }
        hands[turn].removeAll { $0 == card }
        trick.append(card)
        if trick.count == TwoPlayers.count { phase = .trickComplete }
    }

    /// Gives a finished trick to its winner, who may then claim a meld if there are cards left to draw.
    mutating func collectTrick() {
        guard phase == .trickComplete, let winner = trickWinner else { return }
        taken[winner] += trick
        trick = []
        leader = winner
        hasMelded = false
        if !isPlayOut {
            phase = .melding
        } else if hands.allSatisfy(\.isEmpty) {
            finishHand()
        } else {
            phase = .playing
        }
    }

    // MARK: Melds

    var availableMelds: [PinochleMeld] {
        guard phase == .melding, !hasMelded else { return [] }
        return PinochleMelds.available(hand: hands[leader], claimed: melds[leader], trumps: trumps)
    }

    /// The nine of trumps, if the player whose turn it is has one to show.
    var nineToShow: Card? {
        guard phase == .melding else { return nil }
        return hands[leader].first { $0.rank == .nine && $0.suit == trumps && !shownNines.contains($0) }
    }

    mutating func claim(_ meld: PinochleMeld) throws {
        guard availableMelds.contains(meld) else { throw MoveError.meldNotAllowed(meld) }
        melds[leader].append(meld)
        meldPoints[leader] += meld.kind.points
        hasMelded = true
    }

    /// Scores ten. The first nine to appear is swapped for the turned-up card.
    mutating func showNine() throws {
        guard let nine = nineToShow, let upcard else { throw MoveError.nineNotAllowed }
        shownNines.insert(nine)
        meldPoints[leader] += Self.ninePoints
        guard upcard.rank != .nine else { return }
        hands[leader] = (hands[leader].filter { $0 != nine } + [upcard]).sortedForPinochle(trumps: trumps)
        self.upcard = nine
    }

    /// Ends the winner's chance to meld. The winner draws first, and the turned-up card goes last.
    mutating func draw() {
        guard phase == .melding else { return }
        for seat in [leader, TwoPlayers.other(than: leader)] {
            guard let card = stock.popLast() ?? upcard else { continue }
            if card == upcard { upcard = nil }
            hands[seat] = (hands[seat] + [card]).sortedForPinochle(trumps: trumps)
        }
        phase = .playing
    }

    /// Melded cards still in a player's hand, which everyone has seen.
    func shownCards(of seat: Int) -> [Card] {
        guard !isPlayOut else { return [] }
        let shown = Set(melds[seat].flatMap(\.cards)).union(shownNines)
        return hands[seat].filter(shown.contains)
    }

    // MARK: Scoring

    private mutating func finishHand() {
        let trickPoints = taken.indices.map { seat in
            let points = taken[seat].reduce(0) { $0 + $1.rank.pinochlePoints } + (seat == leader ? Self.lastTrickPoints : 0)
            return (points + 3) / 10 * 10 // Only 7, 8 and 9 round up.
        }
        result = HandResult(meldPoints: meldPoints, trickPoints: trickPoints)
        scores = scores.indices.map { scores[$0] + meldPoints[$0] + trickPoints[$0] }
        // If both players get there in the same hand, they play on to a higher target.
        while scores.allSatisfy({ $0 >= target }) { target += Self.extraTarget }
        phase = winner == nil ? .handOver : .gameOver
    }

    var winner: Int? { result == nil ? nil : scores.firstIndex { $0 >= target } }

    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        self = Self(dealer: TwoPlayers.other(than: dealer), scores: scores, target: target, handNumber: handNumber + 1, using: &generator)
    }
}

extension PinochleGame {
    var kind: GameKind { .pinochle }
    var outcome: GameOutcome? { phase == .gameOver ? winner.map { $0 == 0 ? .won : .lost } : nil }

    var isConsistent: Bool {
        let seats = 0..<TwoPlayers.count, isFinished = phase == .handOver || phase == .gameOver
        let cards = hands.flatMap { $0 } + stock + [upcard].compactMap { $0 } + trick + taken.flatMap { $0 }
        guard seats.contains(dealer), seats.contains(leader), handNumber >= 1, target >= Self.firstTarget,
              [hands.count, taken.count, melds.count, meldPoints.count, scores.count].allSatisfy({ $0 == TwoPlayers.count }),
              (meldPoints + scores).allSatisfy({ $0 >= 0 }), cards.count == Self.deck.count, Set(cards) == Set(Self.deck),
              upcard.map({ $0.suit == trumps }) ?? stock.isEmpty, stock.count.isMultiple(of: 2) == (upcard == nil),
              (phase == .trickComplete) == (trick.count == TwoPlayers.count), trick.count <= TwoPlayers.count,
              phase != .melding || (upcard != nil && trick.isEmpty),
              isFinished == hands.allSatisfy(\.isEmpty) || phase == .trickComplete, (result != nil) == isFinished,
              (phase == .gameOver) == (winner != nil) else { return false }
        let sizes = seats.map { hands[$0].count + (trick.count > ($0 == leader ? 0 : 1) ? 1 : 0) }
        return sizes[0] == sizes[1] && sizes[0] <= Self.handSize
    }
}
