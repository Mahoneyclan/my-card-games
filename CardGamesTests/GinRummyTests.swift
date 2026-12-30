// Checks Gin Rummy's rules and scoring (rulebook pages 140–142), and the computer player.
import Testing
@testable import CardGames

@MainActor
struct GinRummyGameTests {
    /// You (seat 0) are about to draw the first stock card; Ann dealt.
    private func game(mine: String, anns: String, draw: String, stockCount: Int = 31, scores: [Int] = [0, 0],
                      handsWon: [Int] = [0, 0]) throws -> GinRummyGame {
        let used = cards(mine) + cards(anns) + cards(draw)
        let rest = Card.deck.filter { !used.contains($0) }
        var game = GinRummyGame(hands: [cards(mine), cards(anns)],
                                stock: Array(rest.prefix(stockCount - 1)) + cards(draw),
                                upcard: rest[rest.count - 1], dealer: 1, scores: scores, handsWon: handsWon)
        try game.pass()
        try game.pass()
        try game.drawFromStock()
        return game
    }

    /// You knock with your best sets, or the ones given, and Ann lays out her best.
    private func goOut(_ game: inout GinRummyGame, discarding card: Card, melds: [[Card]]) throws {
        try game.knock(discarding: card, melds: melds)
        let layOut = try #require(GinRummyModel.move(for: game))
        try layOut(&game)
    }

    private static let twoRuns = "2D 3D 4D 5D 8S 9S 10S"

    @Test func firstCardIsOfferedToBothThenDrawnFromStock() throws {
        var generator = SeededGenerator(seed: 3)
        var game = GinRummyGame(using: &generator)
        #expect(game.hands.map(\.count) == [10, 10])
        #expect(game.stock.count == 31)
        #expect(game.isConsistent)
        #expect(game.turn == 1 - game.dealer)
        #expect(!game.canDrawFromStock)
        try game.pass()
        #expect(game.turn == game.dealer)
        try game.pass()
        #expect(game.turn == 1 - game.dealer)
        #expect(!game.canTakeDiscard)
        try game.drawFromStock()
        #expect(game.phase == .discard)
    }

    @Test func cannotThrowBackTheCardJustTaken() throws {
        var generator = SeededGenerator(seed: 3)
        var game = GinRummyGame(using: &generator)
        let taken = try #require(game.topDiscard)
        try game.takeDiscard()
        #expect(game.discardable.count == 10)
        #expect(throws: GinRummyGame.MoveError.self) { try game.discard(taken) }
    }

    /// Ann's first hand has a run (A 2 3 of spades) and 56 left over. You knock with 6, or go gin.
    /// In the undercut you knock with 9; she lays her 6 of diamonds on your run, leaving 4: 25 + 5.
    @Test(arguments: [
        ("knocker wins the difference", "AH 2C KH", "KC QC JH 9H 7H 6C 4C 3S 2S AS", "3H", 0, 50),
        ("gin scores 25 plus their deadwood", "6D 10H JS", "KC QC JH 9H 7H 6C 4C 3S 2S AS", "7D", 0, 81),
        ("undercut after laying off", "4H 5C KH", "KC QC JC 7H 7C 7S 6D AS AC 2H", "AD", 1, 30)
    ])
    func scoring(why: String, extra: String, anns: String, draw: String, winner: Int, points: Int) throws {
        var game = try game(mine: Self.twoRuns + " " + extra, anns: anns, draw: draw)
        let knock = try #require(game.bestKnock)
        try goOut(&game, discarding: knock.discard, melds: knock.layout.melds)
        let result = try #require(game.result)
        #expect(result.winner == winner, "\(why)")
        #expect(result.points == points, "\(why)")
        #expect(game.handsWon[winner] == 1)
        #expect(game.isConsistent)
    }

    @Test func cannotKnockWithMoreThanTen() throws {
        var game = try game(mine: Self.twoRuns + " AH QH KH", anns: "KC QC JC 7H 7C 7S 6H AS AC 2H", draw: "KD")
        #expect(game.bestKnock == nil)
        #expect(throws: GinRummyGame.MoveError.self) { try game.knock(discarding: cards("KH")[0], melds: []) }
    }

    /// The same cards as the first scoring example: only the sets you made count, so you can't knock without them.
    @Test func onlySetsYouMadeCount() throws {
        var game = try game(mine: Self.twoRuns + " AH 2C KH", anns: "KC QC JH 9H 7H 6C 4C 3S 2S AS", draw: "3H")
        let king = cards("KH")[0]
        #expect(game.melds.isEmpty)
        #expect(throws: GinRummyGame.MoveError.self) { try game.knock(discarding: king, melds: game.melds) }
        try game.makeMeld(cards("3D 5D 4D"))
        try game.makeMeld(cards("8S 9S 10S"))
        try game.makeMeld(cards("2D"), addingTo: 0)
        #expect(game.melds == [cards("2D 3D 4D 5D"), cards("8S 9S 10S")])
        #expect(game.activeHand == cards("2C AH 3H KH"))
        #expect(game.isConsistent)
        try goOut(&game, discarding: king, melds: game.melds)
        #expect(game.result?.points == 50)
    }

    @Test(arguments: [("5D", ["2D 3D 4D"]), ("2D", ["3D 4D 5D"]), ("3D", [])])
    func takingACardOutBreaksTheSetOnlyIfItMust(card: String, left: [String]) throws {
        var game = try game(mine: Self.twoRuns + " AH 2C KH", anns: "KC QC JH 9H 7H 6C 4C 3S 2S AS", draw: "3H")
        try game.makeMeld(cards("2D 3D 4D 5D"))
        game.takeFromMeld(cards(card)[0])
        #expect(game.melds == left.map(cards))
        #expect(game.activeHand.count + game.melds.joined().count == 11)
    }

    @Test(arguments: ["2D 3D", "2D 3D 5D", "2D 3D AH", "KC QC JC"])
    func refusesSetsThatAreNotProper(chosen: String) throws {
        var game = try game(mine: Self.twoRuns + " AH 2C KH", anns: "KC QC JC 9H 7H 6C 4C 3S 2S AS", draw: "3H")
        #expect(throws: GinRummyGame.MoveError.self) { try game.makeMeld(cards(chosen)) }
        #expect(game.melds.isEmpty)
    }

    /// Ann knocks with 6. Your 6 of clubs goes on her run. With your own run made, 31 is left over, so she scores 25.
    /// Without it, the 2 goes on her twos but the 3 and 4 count too: 38 left over, so 32.
    @Test(arguments: [(["2D 3D 4D"], 25), ([], 32)])
    func youArrangeYourSetsAfterAnnKnocks(sets: [String], points: Int) throws {
        var game = GinRummyGame(hands: [cards("2D 3D 4D 6C KH QS 4H 5H AC AS"), cards("7C 8C 9C 10H 10S 10D 2S 2H 2C 6D")],
                                stock: Card.deck.filter {
                                    !cards("2D 3D 4D 6C KH QS 4H 5H AC AS 7C 8C 9C 10H 10S 10D 2S 2H 2C 6D KD JD").contains($0)
                                } + cards("KD"), upcard: cards("JD")[0], dealer: 0)
        try game.pass()
        try game.pass()
        try game.drawFromStock()
        try game.knock(discarding: cards("KD")[0], melds: ["7C 8C 9C", "10H 10S 10D", "2S 2H 2C"].map(cards))
        #expect(game.phase == .layOut)
        #expect(game.turn == 0)
        #expect(game.result == nil)
        #expect(game.isConsistent)
        for set in sets { try game.makeMeld(cards(set)) }
        try game.layOut(melds: game.melds)
        #expect(game.result?.winner == 1)
        #expect(game.result?.layouts[0].laidOff.contains(cards("6C")[0]) == true)
        #expect(game.result?.points == points)
    }

    @Test func handIsTiedWhenOnlyTwoStockCardsAreLeft() throws {
        var game = try game(mine: Self.twoRuns + " AH QH KH", anns: "KC QC JC 7H 7C 7S 6H AS AC 2H", draw: "KD", stockCount: 3)
        try game.discard(cards("KH")[0])
        #expect(game.phase == .handOver)
        #expect(game.result?.winner == nil)
        #expect(game.scores == [0, 0])
        var generator = SeededGenerator(seed: 1)
        game.startNextHand(using: &generator)
        #expect(game.dealer == 1, "The same dealer deals again")
    }

    /// 60 + 50 = 110 ends the game. Then + 100 = 210 (420 if doubled), + 25 for each of your three hands.
    @Test(arguments: [
        ([60, 30], [2, 1], [285, 55], false),
        ([60, 0], [2, 0], [495, 0], true)
    ] as [([Int], [Int], [Int], Bool)])
    func endOfGameBonuses(before: [Int], handsWon: [Int], final: [Int], doubled: Bool) throws {
        var game = try game(mine: Self.twoRuns + " AH 2C KH", anns: "KC QC JH 9H 7H 6C 4C 3S 2S AS", draw: "3H",
                            scores: before, handsWon: handsWon)
        try goOut(&game, discarding: cards("KH")[0], melds: #require(game.bestKnock).layout.melds)
        #expect(game.phase == .gameOver)
        #expect(game.gameWinner == 0)
        #expect(game.isDoubled == doubled)
        #expect(game.finalScores == final)
    }

    /// The computer plays both seats through whole games, with every card and point accounted for.
    @Test(arguments: [UInt64(1), 2, 3])
    func wholeGamesAddUp(seed: UInt64) throws {
        var generator = SeededGenerator(seed: seed)
        var game = GinRummyGame(using: &generator)
        var expected = [0, 0], moves = 0
        while game.phase != .gameOver {
            #expect(game.isConsistent)
            moves += 1
            try #require(moves < 5000, "The game should finish")
            if let move = GinRummyModel.move(for: game) {
                try move(&game)
                if let result = game.result, let winner = result.winner { expected[winner] += result.points }
            } else {
                game.startNextHand(using: &generator)
            }
        }
        #expect(game.scores == expected)
    }
}

@MainActor
struct GinRummyComputerPlayerTests {
    @Test(arguments: [("KC", true), ("9H", false), ("5D", true)])
    func takesOnlyUsefulDiscards(top: String, wanted: Bool) {
        let view = GinRummyTurnView(hand: cards("KH KS 3D 4D 8C JH QC 2S 6H AC"), discards: cards(top),
                                    opponentPickedUp: [], stockCount: 25, discardable: [])
        #expect(GinRummyComputerPlayer.wantsDiscard(view) == wanted)
    }

    @Test(arguments: [(0, 30, true), (10, 30, true), (10, 10, false), (4, 10, true), (10, 2, true)])
    func knocksEarlyOrWithALowCount(deadwood: Int, stock: Int, expected: Bool) {
        let view = GinRummyTurnView(hand: [], discards: [], opponentPickedUp: [], stockCount: stock, discardable: [])
        #expect(GinRummyComputerPlayer.shouldKnock(deadwood: deadwood, view) == expected)
    }

    /// The careless player draws from the stock, throws any card, and knocks whenever it can.
    @Test func beatsACarelessPlayer() throws {
        var generator = SeededGenerator(seed: 5)
        var wins = [0, 0]
        for _ in 0..<60 {
            var game = GinRummyGame(using: &generator)
            while game.result == nil {
                if game.turn == 1 || game.phase == .layOut {
                    let move = try #require(GinRummyModel.move(for: game))
                    try move(&game)
                } else if game.canPass {
                    try game.pass()
                } else if game.canDrawFromStock {
                    try game.drawFromStock()
                } else if let knock = game.bestKnock {
                    try game.knock(discarding: knock.discard, melds: knock.layout.melds)
                } else {
                    try game.discard(#require(game.discardable.randomElement(using: &generator)))
                }
            }
            if let winner = game.result?.winner { wins[winner] += 1 }
        }
        #expect(wins[1] > wins[0] * 3)
    }

    @Test func annPlaysUntilItIsYourTurn() async throws {
        // A fixed deal where Ann goes first and has no use for the king. In a random deal she can
        // occasionally knock on her very first turn.
        let mine = cards("2D 3D 4D 5D 8S 9S 10S AH 2C KH"), anns = cards("QC JH 9H 7H 6C 4C 3S 2S AS 10D")
        let rest = Card.deck.filter { !(mine + anns + cards("KD")).contains($0) }
        let storage = FakeStorage()
        try await storage.save(GinRummyGame(hands: [mine, anns], stock: rest, upcard: cards("KD")[0], dealer: 0),
                               name: "gin-rummy")
        let model = GinRummyModel(storage: storage, pause: { _ in })
        await model.session.start()
        await model.session.settle()
        #expect(model.turnGame?.phase == .offerToDealer)
        #expect(model.session.notice == nil)
    }

    /// Choosing cards on screen: lifting, making a set, being told why not, adding, taking out and discarding.
    @Test func liftingCardsAndMakingSets() async throws {
        let mine = cards("2D 3D 4D 5D 8S 9S 10S AH 2C KH"), anns = cards("KC QC JH 9H 7H 6C 4C 3S 2S AS")
        let rest = Card.deck.filter { !(mine + anns + cards("QD")).contains($0) }
        let storage = FakeStorage()
        try await storage.save(GinRummyGame(hands: [mine, anns], stock: rest, upcard: cards("QD")[0], dealer: 1),
                               name: "gin-rummy")
        let model = GinRummyModel(storage: storage, pause: { _ in })
        await model.session.start()
        model.takeDiscard()
        func lift(_ text: String) { for card in cards(text) { model.lift(card) } }

        lift("2D 4D 5D")
        model.makeSet()
        #expect(model.hint == "Those cards are one suit, but not in a row")
        #expect(model.lifted.count == 3, "The cards stay lifted so you can fix the choice")
        lift("2D 3D")
        model.makeSet()
        #expect(model.game?.melds == [cards("3D 4D 5D")])
        #expect(model.lifted.isEmpty)
        #expect(model.hint == nil)
        lift("2D")
        model.tapSet(0, card: cards("4D")[0])
        #expect(model.game?.melds == [cards("2D 3D 4D 5D")])
        model.tapSet(0, card: cards("2D")[0])
        #expect(model.game?.melds == [cards("3D 4D 5D")])

        lift("QD")
        #expect(model.knockCount == nil)
        model.discard()
        #expect(model.hint == "You can't throw back the card you just took")
        lift("QD KH")
        model.discard()
        #expect(model.game?.discards.last == cards("KH")[0])
        #expect(model.lifted.isEmpty)
        await model.session.settle()
        #expect(model.game?.melds == [cards("3D 4D 5D")], "Sets stay while Ann plays")

        lift("2D")
        model.session.newGame()
        #expect(model.lifted.isEmpty, "Nothing carries over to a new game")
        #expect(model.game?.melds.isEmpty == true)
    }
}
