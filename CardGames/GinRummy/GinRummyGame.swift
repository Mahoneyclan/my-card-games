// The rules of Gin Rummy (rulebook pages 140–142): drawing, discarding, knocking, going gin and scoring.
import Foundation

struct GinRummyGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        /// The first face-up card is offered to the non-dealer, then the dealer.
        case offerToNonDealer, offerToDealer
        /// Both refused it, so the non-dealer must draw from the stock.
        case drawFromStock
        case draw, discard, handOver, gameOver
        /// One player has gone out, and the other arranges their cards before the scores are counted.
        case layOut
    }

    enum MoveError: Error { case notAllowed(String) }

    struct HandResult: Codable, Equatable, Sendable {
        /// Nil when the stock ran out and nobody scored.
        let knocker: Int?
        let winner: Int?
        let points: Int
        let isGin: Bool
        let layouts: [MeldLayout]
    }

    /// The seat that makes its own sets. The other seat is the computer's.
    static let person = 0
    static let handSize = 10
    static let knockLimit = 10
    static let handBonus = 25
    static let gameTarget = 100
    static let gameBonus = 100
    /// The last two cards of the stock may not be drawn.
    static let undrawable = 2

    private(set) var hands: [[Card]]
    private(set) var stock: [Card]
    /// The last card is the one on top.
    private(set) var discards: [Card]
    private(set) var dealer: Int
    private(set) var turn: Int
    private(set) var phase = Phase.offerToNonDealer
    private(set) var drawnCard: Card?
    private(set) var drewFromDiscards = false
    /// Cards each player has openly taken from the discards and still holds.
    private(set) var pickedUp: [[Card]] = [[], []]
    private(set) var scores: [Int]
    private(set) var handsWon: [Int]
    private(set) var handNumber = 1
    private(set) var result: HandResult?
    /// What the player who went out laid down, while the other player arranges their cards.
    private(set) var knockerLayout: MeldLayout?
    /// Nil in games saved before players made their own sets.
    private var madeMelds: [[Card]]?

    init(hands: [[Card]], stock: [Card], upcard: Card, dealer: Int, scores: [Int] = [0, 0], handsWon: [Int] = [0, 0]) {
        self.hands = hands
        self.stock = stock
        discards = [upcard]
        self.dealer = dealer
        turn = 1 - dealer
        self.scores = scores
        self.handsWon = handsWon
    }

    /// A new game. The book cuts for first dealer, which is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0...1, using: &generator), scores: [0, 0], handsWon: [0, 0], using: &generator)
    }

    private init(dealer: Int, scores: [Int], handsWon: [Int], using generator: inout some RandomNumberGenerator) {
        var deck = Card.deck.shuffled(using: &generator)
        var hands: [[Card]] = [[], []]
        for index in 0..<(Self.handSize * 2) { hands[(1 - dealer + index) % 2].append(deck.removeLast()) }
        let upcard = deck.removeLast()
        self.init(hands: hands, stock: deck, upcard: upcard, dealer: dealer, scores: scores, handsWon: handsWon)
    }

    var topDiscard: Card? { discards.last }
    var canTakeDiscard: Bool {
        [.offerToNonDealer, .offerToDealer, .draw].contains(phase) && !discards.isEmpty
    }
    var canPass: Bool { phase == .offerToNonDealer || phase == .offerToDealer }
    var canDrawFromStock: Bool { (phase == .draw || phase == .drawFromStock) && stock.count > Self.undrawable }

    /// Cards the player may discard. The book bars throwing back the card just taken from the discards.
    var discardable: [Card] {
        guard phase == .discard else { return [] }
        return hands[turn].filter { !(drewFromDiscards && $0 == drawnCard) }
    }

    /// The discard that leaves the least deadwood, if that's low enough to knock.
    var bestKnock: (discard: Card, layout: MeldLayout)? {
        let options = discardable.map { card in (discard: card, layout: MeldFinder.best(hands[turn].filter { $0 != card })) }
        guard let best = options.min(by: { $0.layout.deadwoodValue < $1.layout.deadwoodValue }),
              best.layout.deadwoodValue <= Self.knockLimit else { return nil }
        return best
    }

    mutating func pass() throws {
        guard canPass else { throw MoveError.notAllowed("pass") }
        phase = phase == .offerToNonDealer ? .offerToDealer : .drawFromStock
        turn = 1 - turn
    }

    mutating func takeDiscard() throws {
        guard canTakeDiscard, let card = discards.popLast() else { throw MoveError.notAllowed("take the discard") }
        pickedUp[turn].append(card)
        receive(card, fromDiscards: true)
    }

    mutating func drawFromStock() throws {
        guard canDrawFromStock, let card = stock.popLast() else { throw MoveError.notAllowed("draw from the stock") }
        receive(card, fromDiscards: false)
    }

    /// Puts cards from the person's active hand into a new set, or adds them to one already made.
    mutating func makeMeld(_ cards: [Card], addingTo index: Int? = nil) throws {
        var melds = melds
        guard result == nil, Set(cards).isSubset(of: activeHand),
              index.map(melds.indices.contains) != false else { throw MoveError.notAllowed("make a set") }
        let meld = (cards + (index.map { melds[$0] } ?? [])).sortedLow
        guard meld.isMeld else { throw MoveError.notAllowed("make a set of \(meld)") }
        if let index { melds[index] = meld } else { melds.append(meld) }
        madeMelds = melds
    }

    /// Takes a card back out of a set. If the rest no longer make a set, they go back too.
    mutating func takeFromMeld(_ card: Card) {
        madeMelds = melds.map { $0.contains(card) ? $0.filter { $0 != card } : $0 }.filter(\.isMeld)
    }

    mutating func discard(_ card: Card) throws {
        try putDown(card)
        if stock.count <= Self.undrawable {
            // The last drawable card has gone and nobody knocked: no score.
            let layouts = hands.indices.map { seat in
                seat == Self.person ? MeldFinder.arrange(hands[seat], melds: melds) : MeldFinder.best(hands[seat])
            }
            finishHand(HandResult(knocker: nil, winner: nil, points: 0, isGin: false, layouts: layouts))
        } else {
            turn = 1 - turn
            phase = .draw
        }
    }

    /// Goes out with the melds given, if they leave 10 or less. The other player then lays out their cards.
    mutating func knock(discarding card: Card, melds: [[Card]]) throws {
        let hand = hands[turn].filter { $0 != card }
        let mine = MeldFinder.arrange(hand, melds: melds)
        guard Self.canUse(melds, from: hand), mine.deadwoodValue <= Self.knockLimit else {
            throw MoveError.notAllowed("knock")
        }
        try putDown(card)
        knockerLayout = mine
        turn = 1 - turn
        phase = .layOut
    }

    /// The other player's melds, once someone has gone out. Leftovers are added to the knocker's melds, but not after gin.
    mutating func layOut(melds: [[Card]]) throws {
        guard phase == .layOut, let mine = knockerLayout, Self.canUse(melds, from: hands[turn]) else {
            throw MoveError.notAllowed("lay out cards")
        }
        let knocker = 1 - turn
        let theirs = MeldFinder.arrange(hands[turn], melds: melds, layingOffOnto: mine.isGin ? [] : mine.melds)
        let difference = theirs.deadwoodValue - mine.deadwoodValue
        let isUndercut = !mine.isGin && difference <= 0
        knockerLayout = nil
        finishHand(HandResult(knocker: knocker, winner: isUndercut ? turn : knocker,
                              points: abs(difference) + (mine.isGin || isUndercut ? Self.handBonus : 0),
                              isGin: mine.isGin, layouts: knocker == 0 ? [mine, theirs] : [theirs, mine]))
    }

    /// Every meld is a proper one, and no card is used twice.
    private static func canUse(_ melds: [[Card]], from hand: [Card]) -> Bool {
        let used = melds.flatMap { $0 }
        return melds.allSatisfy(\.isMeld) && Set(used).count == used.count && Set(used).isSubset(of: hand)
    }

    /// The winner deals next, as in the book's two-player rummy. After a hand with no score, the same dealer deals.
    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        var next = GinRummyGame(dealer: result?.winner ?? dealer, scores: scores, handsWon: handsWon, using: &generator)
        next.handNumber = handNumber + 1
        self = next
    }

    private mutating func receive(_ card: Card, fromDiscards: Bool) {
        hands[turn].append(card)
        drawnCard = card
        drewFromDiscards = fromDiscards
        phase = .discard
    }

    private mutating func putDown(_ card: Card) throws {
        guard discardable.contains(card) else { throw MoveError.notAllowed("discard \(card)") }
        hands[turn].removeAll { $0 == card }
        if turn == Self.person { takeFromMeld(card) }
        pickedUp[turn].removeAll { $0 == card }
        discards.append(card)
        drawnCard = nil
    }

    private mutating func finishHand(_ result: HandResult) {
        self.result = result
        if let winner = result.winner {
            scores[winner] += result.points
            handsWon[winner] += 1
        }
        phase = scores.contains { $0 >= Self.gameTarget } ? .gameOver : .handOver
    }
}

extension GinRummyGame {
    /// The sets the person has made this hand.
    var melds: [[Card]] { madeMelds ?? [] }

    /// The person's cards that aren't in a set, by suit from ace up to king.
    var activeHand: [Card] {
        let melded = Set(melds.flatMap { $0 })
        let left = hands[Self.person].filter { !melded.contains($0) }.sortedLow
        return Suit.allCases.flatMap { suit in left.filter { $0.suit == suit } }
    }

    /// The player who reached 100 first.
    var gameWinner: Int? { phase == .gameOver ? scores.firstIndex { $0 >= Self.gameTarget } : nil }

    /// The winner's score doubles if the other player never won a hand.
    var isDoubled: Bool { gameWinner.map { handsWon[1 - $0] == 0 } ?? false }

    /// Scores with the end-of-game bonuses added.
    var finalScores: [Int] {
        guard let gameWinner else { return scores }
        return scores.indices.map { seat in
            var score = scores[seat]
            if seat == gameWinner { score = (score + Self.gameBonus) * (isDoubled ? 2 : 1) }
            return score + handsWon[seat] * Self.handBonus
        }
    }

    var kind: GameKind { .ginRummy }
    var outcome: GameOutcome? { gameWinner.map { $0 == 0 ? .won : .lost } }

    var isConsistent: Bool {
        let isFinished = phase == .handOver || phase == .gameOver
        guard hands.count == 2, scores.count == 2, handsWon.count == 2, pickedUp.count == 2,
              (0...1).contains(dealer), (0...1).contains(turn), stock.count >= Self.undrawable,
              isFinished == (result != nil), (phase == .layOut) == (knockerLayout != nil),
              Self.canUse(melds, from: hands[Self.person]), result.map({ $0.layouts.count == 2 }) ?? true,
              !canTakeDiscard || topDiscard != nil else { return false }
        for seat in 0...1 where hands[seat].count != Self.handSize + (phase == .discard && seat == turn ? 1 : 0) {
            return false
        }
        let cards = hands.flatMap { $0 } + stock + discards
        return cards.count == Card.deck.count && Set(cards).count == cards.count
    }
}
