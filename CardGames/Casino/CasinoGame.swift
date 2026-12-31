// The rules of Casino for two players (rulebook pages 56–60): dealing, taking, building, leaving cards and scoring.
import Foundation

struct CasinoGame: CardGame {
    /// Raw values are used in saved games, so they must never change.
    enum Phase: String, Codable, Sendable {
        case playing, handOver, gameOver
    }

    enum MoveError: Error { case notAllowed(CasinoMove) }

    /// The last move, for the message at the top and to show which card was played.
    struct Played: Codable, Equatable, Sendable {
        let seat: Int
        let card: Card
        /// Everything taken, with the card itself. Empty if nothing was.
        let taken: [Card]
        /// The value built, if that's what it did.
        var built: Int?
        var isSweep = false
    }

    static let dealtCount = 4
    static let target = 21
    static let mostCards = 27
    static let mostSpades = 7
    static let bigCasino = Card(rank: .ten, suit: .diamonds)
    static let littleCasino = Card(rank: .two, suit: .spades)

    private(set) var hands: [[Card]]
    private(set) var stock: [Card]
    /// Cards on the table that aren't in a build.
    private(set) var loose: [Card]
    private(set) var builds: [CasinoBuild] = []
    private(set) var captured: [[Card]] = [[], []]
    private(set) var sweeps = [0, 0]
    /// Who took cards most recently, and so gets what's left at the end.
    private(set) var lastToTake: Int?
    private(set) var last: Played?
    private(set) var dealer: Int
    private(set) var next: Int
    private(set) var scores: [Int]
    private(set) var handNumber: Int
    private(set) var phase = Phase.playing

    init(hands: [[Card]], loose: [Card], stock: [Card], dealer: Int, scores: [Int] = [0, 0], handNumber: Int = 1) {
        self.hands = hands.map(\.sortedForCribbage)
        self.loose = loose
        self.stock = stock
        self.dealer = dealer
        self.scores = scores
        self.handNumber = handNumber
        next = TwoPlayers.other(than: dealer)
    }

    /// A new game. Cutting for the first deal is simply a random choice.
    init(using generator: inout some RandomNumberGenerator) {
        self.init(dealer: Int.random(in: 0..<TwoPlayers.count, using: &generator), scores: [0, 0], handNumber: 1, using: &generator)
    }

    private init(dealer: Int, scores: [Int], handNumber: Int, using generator: inout some RandomNumberGenerator) {
        let pack = Card.deck.shuffled(using: &generator), size = Self.dealtCount
        self.init(hands: [Array(pack[0..<size]), Array(pack[size..<size * 2])], loose: Array(pack[size * 2..<size * 3]),
                  stock: Array(pack[(size * 3)...]), dealer: dealer, scores: scores, handNumber: handNumber)
    }

    /// Whose turn it is, or nil when nobody can act.
    var turn: Int? { phase == .playing ? next : nil }

    // MARK: Moves

    /// The builds that would be on the table after a build move, or nil if it isn't allowed.
    private func result(ofBuilding move: CasinoMove, value: Int, by seat: Int) -> [CasinoBuild]? {
        guard value <= CasinoRules.highestBuild, let own = move.card.rank.casinoValue,
              hands[seat].contains(where: { $0 != move.card && $0.rank.casinoValue == value }) else { return nil }
        // A build of the same value gains groups. One of a lower value joins the played card to make a higher build.
        let same = move.builds.filter { builds[$0].value == value }, lower = move.builds.subtracting(same)
        guard same.count <= 1, lower.count <= 1, lower.allSatisfy({ builds[$0].groups.count == 1 && builds[$0].value < value }) else { return nil }
        var items: [(item: [Card], value: Int)] = [([move.card], own)]
        for card in move.loose {
            guard let value = card.rank.casinoValue else { return nil }
            items.append(([card], value))
        }
        for index in lower { items.append((builds[index].cards, builds[index].value)) }
        guard let groups = CasinoRules.groups(of: items, value: value)?.map({ $0.flatMap { $0 } }) else { return nil }
        // Raising a build takes a card from the hand, not one from the table.
        if let index = lower.first, !groups.contains(where: { $0.contains(move.card) && Set(builds[index].cards).isSubset(of: $0) }) { return nil }
        // On its own, a card only makes a build if it's added to one.
        guard !move.loose.isEmpty || !lower.isEmpty || !same.isEmpty else { return nil }
        let old = same.first.map { builds[$0].groups } ?? []
        return builds.indices.filter { !move.builds.contains($0) }.map { builds[$0] } + [CasinoBuild(value: value, groups: old + groups, owner: seat)]
    }

    func isAllowed(_ move: CasinoMove) -> Bool {
        guard let turn, hands[turn].contains(move.card), move.loose.isSubset(of: loose), move.builds.isSubset(of: Set(builds.indices)) else { return false }
        let left: [CasinoBuild]
        switch move.kind {
        case .take:
            guard CasinoRules.canTake(move.card, loose: move.loose, builds: move.builds.map { builds[$0] }) else { return false }
            left = builds.indices.filter { !move.builds.contains($0) }.map { builds[$0] }
        case .build(let value):
            guard let after = result(ofBuilding: move, value: value, by: turn) else { return false }
            left = after
        case .leave:
            // Whoever owns a build must deal with it, or build again.
            guard move.loose.isEmpty, move.builds.isEmpty, !builds.contains(where: { $0.owner == turn }) else { return false }
            left = builds
        }
        // Keep a card for every build you own.
        return left.filter { $0.owner == turn }.allSatisfy { build in
            hands[turn].contains { $0 != move.card && $0.rank.casinoValue == build.value }
        }
    }

    /// Everything this card could do with these cards from the table.
    func moves(for card: Card, loose: Set<Card>, builds: Set<Int>) -> [CasinoMove] {
        let kinds: [CasinoMove.Kind] = [.take] + (1...CasinoRules.highestBuild).map { .build(value: $0) } + [.leave]
        return kinds.map { CasinoMove(card: card, kind: $0, loose: loose, builds: builds) }.filter(isAllowed)
    }

    mutating func play(_ move: CasinoMove) throws {
        guard isAllowed(move) else { throw MoveError.notAllowed(move) }
        let seat = next
        var played = Played(seat: seat, card: move.card, taken: [])
        switch move.kind {
        case .take:
            let cards = loose.filter(move.loose.contains) + move.builds.sorted().flatMap { builds[$0].cards }
            builds = builds.indices.filter { !move.builds.contains($0) }.map { builds[$0] }
            loose.removeAll(where: move.loose.contains)
            captured[seat] += cards + [move.card]
            lastToTake = seat
            let isSweep = loose.isEmpty && builds.isEmpty
            if isSweep { sweeps[seat] += 1 }
            played = Played(seat: seat, card: move.card, taken: cards + [move.card], isSweep: isSweep)
        case .build(let value):
            builds = result(ofBuilding: move, value: value, by: seat) ?? builds
            loose.removeAll(where: move.loose.contains)
            played.built = value
        case .leave:
            loose.append(move.card)
        }
        hands[seat].removeAll { $0 == move.card }
        last = played
        next = TwoPlayers.other(than: seat)
        if hands.allSatisfy(\.isEmpty) { dealAgain() }
    }

    /// Four more cards each, or the end of the hand once the stock has gone.
    private mutating func dealAgain() {
        guard !stock.isEmpty else { return finishHand() }
        for seat in [TwoPlayers.other(than: dealer), dealer] {
            hands[seat] = Array(stock.suffix(Self.dealtCount)).sortedForCribbage
            stock.removeLast(Self.dealtCount)
        }
    }

    // MARK: Scoring

    private mutating func finishHand() {
        // Not a sweep, even if it clears the table. Nothing is left in a build, because its owner had to take it.
        captured[lastToTake ?? dealer] += loose
        loose = []
        scores = scores.indices.map { scores[$0] + points(for: $0).total }
        phase = winner == nil ? .handOver : .gameOver
    }

    struct Points: Equatable, Sendable {
        var cards = 0, spades = 0, bigCasino = 0, littleCasino = 0, aces = 0, sweeps = 0
        var total: Int { cards + spades + bigCasino + littleCasino + aces + sweeps }
    }

    /// What a player's captured cards are worth so far.
    func points(for seat: Int) -> Points {
        let cards = captured[seat]
        return Points(cards: cards.count >= Self.mostCards ? 3 : 0, spades: cards.count { $0.suit == .spades } >= Self.mostSpades ? 1 : 0,
                      bigCasino: cards.contains(Self.bigCasino) ? 2 : 0, littleCasino: cards.contains(Self.littleCasino) ? 1 : 0,
                      aces: cards.count { $0.rank == .ace }, sweeps: sweeps[seat])
    }

    /// The higher score once somebody reaches the target. If they're level, another hand decides it.
    var winner: Int? {
        guard hands.allSatisfy(\.isEmpty), scores.contains(where: { $0 >= Self.target }), scores[0] != scores[1] else { return nil }
        return scores[0] > scores[1] ? 0 : 1
    }

    mutating func startNextHand(using generator: inout some RandomNumberGenerator) {
        guard phase == .handOver else { return }
        self = Self(dealer: TwoPlayers.other(than: dealer), scores: scores, handNumber: handNumber + 1, using: &generator)
    }
}

extension CasinoGame {
    var kind: GameKind { .casino }
    var outcome: GameOutcome? { phase == .gameOver ? winner.map { $0 == 0 ? .won : .lost } : nil }

    var isConsistent: Bool {
        let seats = 0..<TwoPlayers.count, cards = hands.flatMap { $0 } + stock + loose + builds.flatMap(\.cards) + captured.flatMap { $0 }
        guard seats.contains(dealer), seats.contains(next), handNumber >= 1,
              [hands.count, captured.count, sweeps.count, scores.count].allSatisfy({ $0 == TwoPlayers.count }),
              (sweeps + scores).allSatisfy({ $0 >= 0 }), cards.count == Card.deck.count, Set(cards) == Set(Card.deck),
              stock.count.isMultiple(of: Self.dealtCount * TwoPlayers.count),
              (phase == .playing) == hands.contains(where: { !$0.isEmpty }), (phase == .gameOver) == (winner != nil) else { return false }
        let areBuildsRight = builds.allSatisfy { build in
            seats.contains(build.owner) && !build.groups.isEmpty
                && build.groups.allSatisfy { $0.compactMap(\.rank.casinoValue).reduce(0, +) == build.value }
                && hands[build.owner].contains { $0.rank.casinoValue == build.value }
        }
        // Players take turns, so whoever is next has as many cards as the other, or one more.
        let difference = hands[next].count - hands[TwoPlayers.other(than: next)].count
        return areBuildsRight && (phase != .playing || (0...1).contains(difference))
    }
}
