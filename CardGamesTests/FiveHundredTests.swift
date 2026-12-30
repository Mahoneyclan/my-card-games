// Checks Five Hundred against the rulebook, pages 76–78, and that the computer bids and plays sensibly.
import Testing
@testable import CardGames

@MainActor
struct FiveHundredTests {
    private func bid(_ tricks: Int, _ strain: Strain) -> Bid { Bid(tricks: tricks, strain: strain) }

    /// Seat 0 leads bidding. Everyone gets the hand named, and the widow is what's left of the pack.
    private func game(_ hands: [String], scores: [Int] = [0, 0]) -> FiveHundredGame {
        let hands = hands.map(cards)
        let widow = FiveHundredGame.deck.filter { !hands.joined().contains($0) }
        return FiveHundredGame(hands: hands, widow: widow, dealer: 3, scores: scores)
    }

    private static let hands = [
        "Joker JH JD AH KH QH 10H 9H 8H 7H", "AS KS QS JS 10S 9S 8S 7S 6S 5S",
        "AC KC QC JC 10C 9C 8C 7C 6C 5C", "AD KD QD 10D 9D 8D 7D 6D 5D 6H"
    ] // The widow is 5H 4H 4S.

    /// Seat 0 takes the contract and throws back the widow.
    private func contracted(_ hands: [String], _ bid: Bid, scores: [Int] = [0, 0]) throws -> FiveHundredGame {
        var game = game(hands, scores: scores)
        try game.call(bid)
        for _ in 0..<3 { try game.call(nil) }
        try game.discard(game.widow)
        return game
    }

    /// The next automatic move, with the computer choosing for whoever's turn it is.
    private func step(_ game: inout FiveHundredGame) throws {
        let move = try #require(FiveHundredModel.move(for: game))
        try move(&game)
    }

    private func playOut(_ game: inout FiveHundredGame) throws {
        while game.result == nil { try step(&game) }
    }

    @Test func dealsTenEachAndThreeToTheWidow() {
        var generator = SeededGenerator(seed: 1)
        let game = FiveHundredGame(using: &generator)
        #expect(FiveHundredGame.deck.count == 43)
        #expect(game.hands.map(\.count) == [10, 10, 10, 10])
        #expect(game.turn == (game.dealer + 1) % 4)
        #expect(game.isConsistent)
    }

    /// Corners and middle of the book's scoring table.
    @Test(arguments: [(6, Strain.spades, 40), (6, .noTrumps, 120), (7, .hearts, 200), (8, .clubs, 260), (10, .spades, 440), (10, .noTrumps, 520)])
    func bidValues(tricks: Int, strain: Strain, value: Int) {
        #expect(bid(tricks, strain).value == value)
    }

    @Test func biddingGoesUpAndPassingIsFinal() throws {
        var game = game(Self.hands)
        try game.call(bid(6, .clubs))
        #expect(throws: FiveHundredGame.MoveError.self) { try game.call(bid(6, .spades)) }
        try game.call(nil)
        try game.call(bid(6, .hearts))
        try game.call(bid(7, .spades))
        try game.call(bid(7, .clubs))
        #expect(game.turn == 2, "Seat 1 passed, so it's skipped")
        try game.call(nil)
        try game.call(nil)
        #expect(game.phase == .widow)
        #expect(game.bidder == 0)
        #expect(game.contract == bid(7, .clubs))
        #expect(game.hands[0].count == 13)
        #expect(game.isConsistent)
    }

    @Test func everyonePassingDealsAgain() throws {
        var game = game(Self.hands, scores: [100, 60])
        for _ in 0..<4 { try game.call(nil) }
        #expect(game.phase == .allPassed)
        #expect(game.isConsistent)
        var generator = SeededGenerator(seed: 2)
        game.startNextHand(using: &generator)
        #expect(game.phase == .bidding)
        #expect(game.dealer == 0)
        #expect(game.scores == [100, 60])
        #expect(game.handNumber == 1)
    }

    @Test(arguments: [
        ("trumps run joker, right bower, left bower, ace", Strain.hearts, "AH JD JH Joker", [0, 1, 2, 3]),
        ("a small trump beats an ace", .hearts, "AC 5H KC QC", [1]),
        ("off-suit cards can't win", .hearts, "6C AS KD 7C", [3]),
        ("no bowers without trumps", .noTrumps, "JH JD AH KH", [2]),
        ("the joker wins without trumps", .noTrumps, "AH Joker KH QH", [1])
    ])
    func whoWins(why: String, strain: Strain, trick: String, winners: [Int]) {
        // The first case lists cards from weakest to strongest, so each new card takes the lead.
        for count in winners.count > 1 ? Array(1...4) : [4] {
            let table = FiveHundredTrick(trick: Trick(leader: 0, cards: Array(cards(trick).prefix(count))), strain: strain)
            #expect(table.winningSeat == (winners.count > 1 ? winners[count - 1] : winners[0]), "\(why)")
        }
    }

    @Test(arguments: [
        ("the left bower follows trumps", Strain.hearts, "AH", "JD 5C 6D", "JD"),
        ("the left bower doesn't follow its own suit", .hearts, "AD", "JD 5C 6D", "6D"),
        ("the joker follows trumps", .hearts, "AH", "Joker 5C", "Joker"),
        ("the joker is always allowed without trumps", .noTrumps, "AH", "Joker 5H 6C", "5H Joker"),
        ("anything goes when you can't follow", .noTrumps, "AH", "Joker 5C 6D", "Joker 5C 6D")
    ])
    func followingSuit(why: String, strain: Strain, led: String, hand: String, legal: String) {
        let table = FiveHundredTrick(trick: Trick(leader: 0, cards: cards(led)), strain: strain)
        #expect(Set(table.legalCards(in: cards(hand))) == Set(cards(legal)), "\(why)")
    }

    @Test func aLedJokerNamesASuitButNotOneYouHaveShownYouLack() throws {
        var game = game(["AC KC 5S 6S 7S 8S 9S 10S 5C 6C", "Joker AD KD QD JD 10D 9D 8D 7D 6D",
                         "AH KH QH JH 10H 9H 8H 7H 6H 5H", "7C 8C 9C 10C JC QC 5D 4H 4S QS"])
        try game.call(nil)
        try game.call(bid(7, .noTrumps))
        for _ in 0..<2 { try game.call(nil) }
        try game.discard(cards("AS KS JS"))
        #expect(game.jokerSuits == Suit.allCases)
        try game.play(cards("6D")[0])
        for card in cards("5H 5D 5S") { try game.play(card) } // Nobody follows with a diamond above the 6.
        game.collectTrick()
        #expect(game.turn == 1)
        try game.play(cards("7D")[0])
        for card in cards("6H 4H 6S") { try game.play(card) }
        game.collectTrick()
        #expect(throws: FiveHundredGame.MoveError.self, "A suit must be named") { try game.play(.joker) }
        try game.play(.joker, jokerSuit: .clubs)
        #expect(game.table?.ledSuit == .clubs)
        try game.play(cards("7H")[0])
        #expect(Set(game.legalCards) == Set(cards("7C 8C 9C 10C JC QC")))
        #expect(game.voids[2] == [.diamonds, .clubs])
        #expect(game.isConsistent)
    }

    /// Seat 0 holds the ten best hearts, so it wins every trick with hearts as trumps.
    @Test(arguments: [(7, 250), (8, 300), (10, 500)])
    func winningEveryTrickScoresAtLeast250(tricks: Int, points: Int) throws {
        var game = try contracted(Self.hands, bid(tricks, .hearts))
        try playOut(&game)
        #expect(game.tricks(forSide: 0) == 10)
        #expect(game.result?.points == [points, 0])
        #expect(game.phase == (points >= 500 ? .gameOver : .handOver))
    }

    /// Seats 1 and 3 take every trick: the bid is lost, and 10 points a trick is enough to win the game.
    @Test func failingLosesTheBidAndOthersScoreTenATrick() throws {
        var game = game(["5H 6H 7H 5D 6D 7D 5C 6C 7C 4H", "Joker JS JC AS KS QS 10S 9S 8S 7S",
                         "8H 9H 10H 8D 9D 10D 8C 9C 10C KH", "QH AH JH QD KD AD QC KC AC JD"],
                        scores: [0, 450])
        try game.call(bid(6, .spades))
        for _ in 0..<3 { try game.call(nil) }
        try game.discard(game.widow)
        try playOut(&game)
        #expect(game.tricks(forSide: 1) == 10)
        #expect(game.result == .init(isMade: false, points: [-40, 100]))
        #expect(game.scores == [-40, 550])
        #expect(game.winningSide == 1)
    }

    @Test(arguments: [([300, 480], 0), ([200, 500], 0), ([-300, 490], nil)] as [([Int], Int?)])
    func biddingSideWinsIfBothReach500(before: [Int], winner: Int?) throws {
        // Seat 0 makes ten hearts for 500 here, so seats 1 and 3 add nothing.
        var game = try contracted(Self.hands, bid(10, .hearts), scores: before)
        try playOut(&game)
        #expect(game.winningSide == winner)
    }

    /// The computer plays all four seats, with every card and point accounted for.
    @Test(arguments: [UInt64(1), 2, 3])
    func wholeGamesAddUp(seed: UInt64) throws {
        var generator = SeededGenerator(seed: seed)
        var game = FiveHundredGame(using: &generator)
        var expected = [0, 0], moves = 0
        while game.phase != .gameOver {
            #expect(game.isConsistent)
            moves += 1
            try #require(moves < 20_000, "The game should finish")
            if game.phase == .handOver || game.phase == .allPassed {
                game.startNextHand(using: &generator)
                continue
            }
            try step(&game)
            if let result = game.result {
                #expect(game.tricksWon.reduce(0, +) == 10)
                expected = zip(expected, result.points).map(+)
            }
        }
        #expect(game.scores == expected)
    }

    /// Bids should usually succeed, but not so often that the computer is being timid.
    @Test func bidsAreSensible() throws {
        var generator = SeededGenerator(seed: 11)
        var made = 0, failed = 0, passedOut = 0
        var game = FiveHundredGame(using: &generator)
        for _ in 0..<250 {
            while game.result == nil, game.phase != .allPassed { try step(&game) }
            if game.phase == .allPassed { passedOut += 1 } else if game.result?.isMade == true { made += 1 } else { failed += 1 }
            game = FiveHundredGame(using: &generator)
        }
        let success = Double(made) / Double(made + failed)
        #expect((0.55...0.85).contains(success), "Made \(made), failed \(failed)")
        #expect(passedOut < 75, "Passed out \(passedOut) of 250")
    }

    /// Two careless players pick any legal card against two computer players, who bid six of their best suit.
    @Test func beatsCarelessPlay() throws {
        var generator = SeededGenerator(seed: 5)
        var tricks = [0, 0]
        for hand in 0..<200 {
            var game = FiveHundredGame(using: &generator)
            let strain = Strain.allCases[hand % 5]
            try game.call(bid(6, strain))
            for _ in 0..<3 { try game.call(nil) }
            while game.result == nil {
                if game.phase == .playing, game.turn.map(FiveHundredGame.side) == 1 {
                    let card = try #require(game.legalCards.randomElement(using: &generator))
                    try game.play(card, jokerSuit: card == .joker ? game.jokerSuits.first : nil)
                } else {
                    try step(&game)
                }
            }
            tricks[0] += game.tricks(forSide: 0)
            tricks[1] += game.tricks(forSide: 1)
        }
        #expect(tricks[0] > tricks[1] * 5 / 4)
    }

    /// Bidding, lifting three cards, discarding and leading the joker, as done on screen.
    @Test func playingThroughTheModel() async throws {
        let storage = FakeStorage()
        try await storage.save(game(Self.hands), name: "five-hundred")
        let model = FiveHundredModel(storage: storage, pause: { _ in })
        await model.session.start()
        model.call(bid(10, .noTrumps))
        await model.session.settle()
        #expect(model.game?.phase == .widow)
        for card in cards("5H 4H") { model.tap(card) }
        #expect(!model.canDiscard)
        model.tap(cards("4S")[0])
        model.discard()
        #expect(model.lifted.isEmpty)
        model.tap(.joker)
        #expect(model.isNamingJoker)
        #expect(model.game?.trick.cards.isEmpty == true, "Nothing is played until the suit is named")
        model.leadJoker(as: .spades)
        await model.session.settle()
        #expect(!model.isNamingJoker)
        #expect(model.game?.tricksWon[0] == 1)
        #expect(model.isYourTurn)
        #expect(model.session.notice == nil)
    }
}
