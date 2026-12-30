// Checks Euchre against the rulebook, pages 72–74, and that the computer chooses and plays sensibly.
import Testing
@testable import CardGames

@MainActor
struct EuchreTests {
    /// Seat 3 deals, so seat 0 speaks first. The 9 of hearts is turned up.
    nonisolated private static let hands = ["JH JD AH KH QH", "AS KS QS 10S 9S", "AC KC QC 10C 9C", "AD KD QD 10D 7H"]

    private func game(_ hands: [String] = hands, up: String = "9H", dealer: Int = 3, scores: [Int] = [0, 0]) -> EuchreGame {
        EuchreGame(hands: hands.map(cards), upcard: cards(up)[0], dealer: dealer, scores: scores)
    }

    /// The next automatic move, with the computer choosing for whoever's turn it is.
    private func step(_ game: inout EuchreGame) throws {
        let move = try #require(EuchreModel.move(for: game))
        try move(&game)
    }

    private func playOut(_ game: inout EuchreGame) throws {
        while game.result == nil { try step(&game) }
    }

    @Test func dealsFiveEachAndTurnsOneUp() {
        var generator = SeededGenerator(seed: 1)
        let game = EuchreGame(using: &generator)
        #expect(EuchreGame.deck.count == 32)
        #expect(game.hands.map(\.count) == [5, 5, 5, 5])
        #expect(game.stock.count == 11)
        #expect(game.turn == (game.dealer + 1) % 4)
        #expect(game.isConsistent)
    }

    @Test func acceptingSendsTheCardToTheDealer() throws {
        var game = game()
        #expect(throws: EuchreGame.MoveError.self, "Only the turned-up suit") { try game.choose(.clubs, alone: false) }
        try game.pass()
        try game.choose(.hearts, alone: false)
        #expect(game.maker == 1)
        #expect(game.turn == 3)
        #expect(game.hands[3].count == 6)
        #expect(game.isConsistent)
        try game.discard(cards("10D")[0])
        #expect(game.hands[3].contains(cards("9H")[0]))
        #expect(game.turn == 0, "The dealer's left leads, not the player who chose")
        #expect(game.isConsistent)
    }

    @Test func aRefusedSuitCannotBeNamedAndTwoRoundsOfPassesDealAgain() throws {
        var game = game(scores: [2, 3])
        for _ in 0..<4 { try game.pass() }
        #expect(game.turn == 0)
        #expect(!game.hasPassed(0), "Everyone gets a second chance")
        #expect(throws: EuchreGame.MoveError.self) { try game.choose(.hearts, alone: false) }
        var named = game
        try named.choose(.spades, alone: false)
        #expect(named.phase == .playing)
        #expect(named.hands[3].count == 5, "A card turned down isn't picked up")
        #expect(named.isConsistent)
        for _ in 0..<4 { try game.pass() }
        #expect(game.phase == .allPassed)
        #expect(game.isConsistent)
        var generator = SeededGenerator(seed: 2)
        game.startNextHand(using: &generator)
        #expect(game.dealer == 0)
        #expect(game.scores == [2, 3])
        #expect(game.handNumber == 1)
    }

    /// Seat 2 sits out while seat 0 plays alone, whoever deals. The lead skips a player who's sitting out.
    @Test(arguments: [(3, 0, 4), (1, 3, 4), (2, 3, 3)])
    func playingAlone(dealer: Int, leader: Int, stillHeldByPartner: Int) throws {
        var game = game(dealer: dealer)
        while game.turn != 0 { try game.pass() }
        try game.choose(.hearts, alone: true)
        #expect(game.sittingOut == 2)
        if game.phase == .dealerDiscard { try game.discard(try #require(game.hands[dealer].first)) }
        #expect(game.isPickedUp == (dealer != 2), "A dealer who's sitting out doesn't pick up")
        #expect(game.turn == leader)
        #expect(game.isConsistent)
        for _ in 0..<3 {
            #expect(game.turn != 2)
            try step(&game)
        }
        #expect(game.phase == .trickComplete, "Three cards make a trick")
        #expect(game.isConsistent)
        try playOut(&game)
        #expect(game.hands[2].count == 5)
        #expect(game.result?.points == [4, 0])
    }

    /// Seat 0 has the five best hearts, except in the second case, where it has three and must lose the clubs.
    @Test(arguments: [
        ("all five", hands, 0, [2, 0]),
        ("three or four", ["JH JD AH 8C 7C", "AS KS QS KH QH", "10H 8S 7S 8D 7D", "AC KC AD KD 7H"], 0, [1, 0]),
        ("euchred", hands, 1, [2, 0])
    ])
    func scoring(why: String, hands: [String], maker: Int, points: [Int]) throws {
        var game = game(hands)
        while game.turn != maker { try game.pass() }
        try game.choose(.hearts, alone: false)
        try playOut(&game)
        #expect(game.result?.points == points, "\(why)")
        #expect(game.result?.isMade == (maker == 0))
        #expect(game.isConsistent)
    }

    @Test(arguments: [([3, 4], 0), ([2, 4], nil)] as [([Int], Int?)])
    func firstToFiveWins(before: [Int], winner: Int?) throws {
        var game = game(scores: before)
        try game.choose(.hearts, alone: false)
        try playOut(&game)
        #expect(game.winningSide == winner)
        #expect(game.phase == (winner == nil ? .handOver : .gameOver))
    }

    /// The computer plays all four seats, with every card and point accounted for.
    @Test func wholeGamesAddUp() throws {
        var generator = SeededGenerator(seed: 8)
        var aloneHands = 0
        for _ in 0..<40 {
            var game = EuchreGame(using: &generator)
            var expected = [0, 0], moves = 0
            while game.phase != .gameOver {
                #expect(game.isConsistent)
                moves += 1
                try #require(moves < 5000, "The game should finish")
                if game.phase == .handOver || game.phase == .allPassed {
                    game.startNextHand(using: &generator)
                    continue
                }
                try step(&game)
                if let result = game.result {
                    #expect(game.tricksWon.reduce(0, +) == 5)
                    expected = zip(expected, result.points).map(+)
                    aloneHands += game.isAlone ? 1 : 0
                }
            }
            #expect(game.scores == expected)
        }
        #expect(aloneHands > 0, "Hands played alone should be part of this check")
    }

    /// Choosing trumps should usually pay off, without passing out most hands.
    @Test func choicesAreSensible() throws {
        var generator = SeededGenerator(seed: 11)
        var made = 0, euchred = 0, passedOut = 0
        for _ in 0..<400 {
            var game = EuchreGame(using: &generator)
            while game.result == nil, game.phase != .allPassed { try step(&game) }
            if game.phase == .allPassed { passedOut += 1 } else if game.result?.isMade == true { made += 1 } else { euchred += 1 }
        }
        #expect((0.65...0.9).contains(Double(made) / Double(made + euchred)), "Made \(made), euchred \(euchred)")
        #expect(passedOut < 100, "Passed out \(passedOut) of 400")
    }

    @Test(arguments: [("JH JD AH 7C 7S", "9H", "7C 7S"), ("AC KC AH KH 7S", "9H", "7S")])
    func dealerThrowsTheLeastUsefulCard(hand: String, up: String, sensible: String) throws {
        let thrown = try #require(EuchreComputerCaller.chooseDiscard(cards(hand) + cards(up), .hearts))
        #expect(cards(sensible).contains(thrown))
    }

    /// Accepting as dealer, lifting one card, discarding and playing, as done on screen.
    @Test func playingThroughTheModel() async throws {
        let storage = FakeStorage()
        try await storage.save(game(dealer: 0), name: "euchre")
        let model = EuchreModel(storage: storage, pause: { _ in })
        await model.session.start()
        await model.session.settle()
        #expect(model.isYourTurn, "The others have nothing in hearts worth accepting")
        model.isAlone = true
        model.choose(.hearts)
        #expect(model.game?.isAlone == true)
        #expect(!model.isAlone, "The switch turns off again")
        model.discard()
        #expect(model.game?.phase == .dealerDiscard, "Nothing is lifted yet")
        model.tap(cards("QH")[0])
        model.tap(cards("9H")[0])
        #expect(model.lifted == cards("9H")[0], "Only one card is lifted at a time")
        model.discard()
        await model.session.settle()
        #expect(model.game?.discarded == cards("9H")[0])
        #expect(model.isYourTurn)
        model.tap(try #require(model.playableCards.first))
        await model.session.settle()
        #expect(model.game?.tricksWon[0] == 1)
        #expect(model.session.notice == nil)
    }
}
