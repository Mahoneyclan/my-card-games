// The rules of Whist (rulebook pages 164–168, English scoring): dealing, tricks, honours, games and the rubber.
// Seats 0 and 2 are partners against seats 1 and 3.
import Foundation

struct WhistGame: CardGame {
    /// Raw values are used in saved games, so they must never change. A game to five points can end in `handOver`;
    /// `gameOver` is the end of the rubber.
    enum Phase: String, Codable, Sendable {
        case playing, trickComplete, handOver, gameOver
    }

    enum MoveError: Error { case cardNotAllowed(Card) }

    /// Points for each side from one hand, and for the game if that hand finished it.
    struct HandResult: Codable, Equatable, Sendable {
        let trickPoints: [Int]
        let honourPoints: [Int]
        var finished: FinishedGame?
    }

    struct FinishedGame: Codable, Equatable, Sendable {
        let winner: Int
        let bonus: Int
        /// For winning two games. Zero until then.
        let rubberBonus: Int
    }

    static let seatCount = Trick.seatCount
    static let handSize = Card.deck.count / seatCount
    /// Tricks a side must win before any score.
    static let book = 6
    static let target = 5
    static let gamesToWin = 2
    static let rubberBonus = 2
    static let honourRanks: Set<Rank> = [.ace, .king, .queen, .jack]

    private(set) var hands: [[Card]]
    /// The dealer's last card, turned face up for trumps. It's part of their hand.
    private(set) var upcard: Card
    private(set) var dealer: Int
    private(set) var trick: Trick
    /// Every card from finished tricks this hand.
    private(set) var played: [Card] = []
    private(set) var tricksWon = [0, 0, 0, 0]
    /// Suits each player has shown they have none of.
    private(set) var voids: [Set<Suit>] = [[], [], [], []]
    /// What each side's honours are worth this hand. Kept from the deal, and not shown until the hand is over.
    private(set) var honourPoints: [Int]
    /// Points in the current game, for each side.
    private(set) var gameTrickPoints: [Int]
    private(set) var gameHonourPoints: [Int]
    private(set) var gamesWon: [Int]
    /// Points from finished games, with their bonuses.
    private(set) var totals: [Int]
    private(set) var handNumber = 1
    private(set) var phase = Phase.playing
    private(set) var result: HandResult?

    init(hands: [[Card]], upcard: Card, dealer: Int, gameTrickPoints: [Int] = [0, 0], gameHonourPoints: [Int] = [0, 0],
         gamesWon: [Int] = [0, 0], totals: [Int] = [0, 0]) {
        self.hands = hands.map(\.sortedForHand)
        self.upcard = upcard
        self.dealer = dealer
        self.gameTrickPoints = gameTrickPoints
        self.gameHonourPoints = gameHonourPoints
        self.gamesWon = gamesWon
        self.totals = totals
        trick = Trick(leader: Seats.left(of: dealer))
        honourPoints = Seats.sideNames.indices.map { side in
            let held = (hands[side] + hands[Seats.partner(of: side)]).count { $0.suit == upcard.suit && Self.honourRanks.contains($0.rank) }
            return held >= 3 ? held : 0 // The book gives four points for all four and three for any three.
        }
    }

    /// A new rubber. The book cuts for first dealer, which is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        let dealer = Int.random(in: 0..<Self.seatCount, using: &generator)
        let (hands, upcard) = Self.deal(to: dealer, using: &generator)
        self.init(hands: hands, upcard: upcard, dealer: dealer)
    }

    /// Thirteen cards each, and the dealer's last one to turn up. Solo Whist deals the same way.
    static func deal(to dealer: Int, using generator: inout some RandomNumberGenerator) -> (hands: [[Card]], upcard: Card) {
        let cards = Card.deck.shuffled(using: &generator)
        let hands = (0..<seatCount).map { Array(cards.dropFirst($0 * handSize).prefix(handSize)) }
        return (hands, hands[dealer][handSize - 1])
    }

    // MARK: Playing

    /// Whose turn it is, or nil when nobody can act.
    var turn: Int? { phase == .playing ? trick.nextSeat : nil }
    var trumps: Strain? { upcard.suit.map(Strain.init) }
    var table: TrumpTrick? { trumps.map { TrumpTrick(trick: trick, strain: $0, hasBowers: false) } }

    var legalCards: [Card] {
        guard let turn, let table else { return [] }
        return table.legalCards(in: hands[turn])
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
        if hands.allSatisfy(\.isEmpty) { finishHand() }
    }

    func tricks(forSide side: Int) -> Int { tricksWon[side] + tricksWon[Seats.partner(of: side)] }

    // MARK: Scoring

    /// Points in the current game, honours included.
    var scores: [Int] { zip(gameTrickPoints, gameHonourPoints).map(+) }

    private mutating func finishHand() {
        let trickPoints = Seats.sideNames.indices.map { max(0, tricks(forSide: $0) - Self.book) }
        gameTrickPoints = zip(gameTrickPoints, trickPoints).map(+)
        gameHonourPoints = zip(gameHonourPoints, honourPoints).map(+)
        result = HandResult(trickPoints: trickPoints, honourPoints: honourPoints)
        phase = .handOver
        // If both sides reach five in one hand, the one that scored for tricks wins.
        let reached = scores.indices.filter { scores[$0] >= Self.target }
        if let winner = reached.first(where: { trickPoints[$0] > 0 }) ?? reached.first { finishGame(winner) }
    }

    private mutating func finishGame(_ winner: Int) {
        let loser = 1 - winner
        // The losers' honours no longer count, for the bonus or the total.
        let bonus = switch gameTrickPoints[loser] {
        case 0: 3
        case 1...2: 2
        default: 1
        }
        gamesWon[winner] += 1
        let isRubber = gamesWon[winner] == Self.gamesToWin
        let rubberBonus = isRubber ? Self.rubberBonus : 0
        totals[winner] += scores[winner] + bonus + rubberBonus
        totals[loser] += gameTrickPoints[loser]
        result?.finished = FinishedGame(winner: winner, bonus: bonus, rubberBonus: rubberBonus)
        if isRubber { phase = .gameOver }
    }

    /// The side with more points at the end of the rubber. Nil if they're level, or it isn't over.
    var winningSide: Int? {
        guard phase == .gameOver, totals[0] != totals[1] else { return nil }
        return totals[0] > totals[1] ? 0 : 1
    }

    /// Deals again. The deal moves to the left, and a new game starts if the last one was won.
    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        let isNewGame = result?.finished != nil
        let nextDealer = Seats.left(of: dealer)
        let (hands, upcard) = Self.deal(to: nextDealer, using: &generator)
        var next = WhistGame(hands: hands, upcard: upcard, dealer: nextDealer,
                             gameTrickPoints: isNewGame ? [0, 0] : gameTrickPoints,
                             gameHonourPoints: isNewGame ? [0, 0] : gameHonourPoints, gamesWon: gamesWon, totals: totals)
        next.handNumber = isNewGame ? 1 : handNumber + 1
        self = next
    }
}

extension WhistGame {
    /// Which game of the rubber this is, counting from 1.
    var gameNumber: Int { gamesWon.reduce(0, +) + (result?.finished == nil ? 1 : 0) }

    var kind: GameKind { .whist }
    var outcome: GameOutcome? {
        guard phase == .gameOver else { return nil }
        return winningSide.map { $0 == 0 ? .won : .lost } ?? .tied
    }

    var isConsistent: Bool {
        let seats = 0..<Self.seatCount
        let isFinished = phase == .handOver || phase == .gameOver
        guard seats.contains(dealer), seats.contains(trick.leader), trick.sittingOut == nil,
              [hands.count, tricksWon.count, voids.count].allSatisfy({ $0 == Self.seatCount }),
              [honourPoints, gameTrickPoints, gameHonourPoints, gamesWon, totals].allSatisfy({ $0.count == 2 && $0.allSatisfy { $0 >= 0 } }),
              tricksWon.allSatisfy({ $0 >= 0 }), handNumber >= 1,
              gamesWon.allSatisfy({ $0 <= Self.gamesToWin }), gamesWon.contains(Self.gamesToWin) == (phase == .gameOver),
              (result != nil) == isFinished, isFinished || scores.allSatisfy({ $0 < Self.target }),
              result.map({ $0.trickPoints.count == 2 && $0.honourPoints.count == 2 }) ?? true,
              result?.finished.map({ (0...1).contains($0.winner) }) ?? true,
              (phase == .trickComplete) == trick.isComplete else { return false }
        let cards = hands.flatMap { $0 } + trick.cards + played
        guard cards.count == Card.deck.count, Set(cards) == Set(Card.deck),
              played.count == tricksWon.reduce(0, +) * Self.seatCount, isFinished == (played.count == cards.count),
              Card.deck.contains(upcard) else { return false }
        return Set(seats.map { hands[$0].count + (trick.card(from: $0) == nil ? 0 : 1) }).count == 1
    }

    var turnView: TrumpTurnView? {
        guard let turn, let table else { return nil }
        let known = hands[turn] + trick.cards + played
        return TrumpTurnView(seat: turn, hand: hands[turn], table: table,
                             unseen: Card.deck.filter { !known.contains($0) }, voids: voids, maker: nil)
    }
}
