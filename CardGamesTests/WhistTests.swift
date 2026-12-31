// Checks Whist against the rulebook, pages 164–168, and that the computer plays sensibly.
import Testing
@testable import CardGames

@MainActor
struct WhistTests {
    /// One whole suit each: seat 0 has spades, 1 hearts, 2 diamonds and 3 clubs.
    private static let suits: [Suit] = [.spades, .hearts, .diamonds, .clubs]

    /// Seat 3 deals unless told otherwise, so seat 0 leads.
    private func game(swapping: [(String, String)] = [], up: String, dealer: Int = 3, tricks: [Int] = [0, 0],
                      honours: [Int] = [0, 0], gamesWon: [Int] = [0, 0], totals: [Int] = [0, 0]) -> WhistGame {
        var hands = Self.suits.map { suit in Card.deck.filter { $0.suit == suit } }
        for (a, b) in swapping {
            let (a, b) = (cards(a)[0], cards(b)[0])
            hands = hands.map { $0.map { $0 == a ? b : $0 == b ? a : $0 } }
        }
        return WhistGame(hands: hands, upcard: cards(up)[0], dealer: dealer, gameTrickPoints: tricks,
                         gameHonourPoints: honours, gamesWon: gamesWon, totals: totals)
    }

    private func step(_ game: inout WhistGame) throws {
        let move = try #require(WhistModel.move(for: game))
        try move(&game)
    }

    private func playOut(_ game: inout WhistGame) throws {
        while game.result == nil { try step(&game) }
    }

    @Test func aWholeRubberAddsUp() throws {
        var generator = SeededGenerator(seed: 1)
        var game = WhistGame(using: &generator)
        while game.phase != .gameOver {
            #expect(game.hands.map(\.count) == [13, 13, 13, 13])
            #expect(game.hands[game.dealer].contains(game.upcard))
            #expect(game.turn == (game.dealer + 1) % 4)
            while game.result == nil {
                #expect(game.isConsistent)
                try step(&game)
            }
            #expect(game.isConsistent)
            let dealer = game.dealer, isWon = game.result?.finished != nil
            #expect(isWon == game.scores.contains { $0 >= 5 })
            game.startNextHand(using: &generator)
            if game.phase == .playing {
                #expect(game.dealer == (dealer + 1) % 4)
                #expect(!isWon || game.scores == [0, 0], "A new game starts from nothing")
            }
        }
        #expect(game.gamesWon.contains(2))
    }

    @Test(arguments: [
        ("the highest card of the suit led", "9S KS AD 10S", 1),
        ("a trump beats the suit led, and jacks have no special rank", "KS JC QC 4D", 2)
    ])
    func winsTheTrick(why: String, played: String, winner: Int) {
        let table = TrumpTrick(trick: Trick(leader: 0, cards: cards(played)), strain: .clubs, hasBowers: false)
        #expect(table.winningSeat == winner, "\(why)")
    }

    @Test func theOtherBlackJackIsNotATrump() {
        let table = TrumpTrick(trick: Trick(leader: 0, cards: cards("5S")), strain: .clubs, hasBowers: false)
        #expect(table.legalCards(in: cards("JS 2C 3D")) == cards("JS"), "It must follow spades")
    }

    /// Clubs are trumps, so Cam (seat 3) wins all 13 tricks for Ann and Cam: 7 points, and 4 for honours.
    @Test func sevenTricksOverSixAndAllFourHonours() throws {
        var game = game(up: "2C")
        try playOut(&game)
        #expect(game.result?.trickPoints == [0, 7])
        #expect(game.result?.honourPoints == [0, 4])
        #expect(game.result?.finished == .init(winner: 1, bonus: 3, rubberBonus: 0))
        #expect(game.totals == [0, 14])
        #expect(game.phase == .handOver, "It takes two games to win")
    }

    @Test(arguments: [
        ([(String, String)](), [0, 4]),
        ([("JC", "2S")], [0, 3]),
        ([("JC", "2S"), ("QC", "3S")], [0, 0]),
        ([("JC", "2S"), ("QC", "3S"), ("KC", "2D")], [3, 0]),
        ([("JC", "2H")], [0, 4]) // Shared between partners.
    ])
    func honoursAreCountedForTheSide(swaps: [(String, String)], expected: [Int]) {
        #expect(game(swapping: swaps, up: "2C").honourPoints == expected)
    }

    /// Ann and Cam win every trick. You and Ben hold three honours, which would also take them to five.
    @Test func tricksBeatHonoursWhenBothReachFive() throws {
        // Cam keeps ten clubs with the ace; the king, queen and jack are with you and Ben.
        var game = game(swapping: [("JC", "2S"), ("QC", "3S"), ("KC", "2D")], up: "2C", tricks: [2, 4])
        try playOut(&game)
        let result = try #require(game.result)
        #expect(result.honourPoints == [3, 0])
        #expect(result.trickPoints[1] > 0)
        #expect(game.scores[0] >= 5 && game.scores[1] >= 5)
        #expect(result.finished == .init(winner: 1, bonus: 2, rubberBonus: 0), "Honours don't count towards the losers' points")
        #expect(game.totals[0] == 2, "Nor towards their total")
    }

    /// Clubs win everything for Ann and Cam, whatever the score was.
    @Test(arguments: [(0, 3), (1, 2), (2, 2), (3, 1), (4, 1)])
    func theBonusDependsOnTheLosersPoints(losers: Int, bonus: Int) throws {
        var game = game(up: "2C", tricks: [losers, 0])
        try playOut(&game)
        #expect(game.result?.finished?.bonus == bonus)
    }

    @Test func twoGamesWinTheRubberButTheTotalDecides() throws {
        var game = game(up: "2C", gamesWon: [1, 1], totals: [40, 3])
        try playOut(&game)
        #expect(game.phase == .gameOver)
        #expect(game.gamesWon == [1, 2])
        #expect(game.totals == [40, 3 + 11 + 3 + 2])
        #expect(game.winningSide == 0)
        var tied = self.game(up: "2C", gamesWon: [0, 1], totals: [19, 3])
        try playOut(&tied)
        #expect(tied.phase == .gameOver)
        #expect(tied.winningSide == nil, "Level totals are a tie")
    }

    /// The computer pair should win well over half the tricks against a pair playing at random.
    @Test func beatsCarelessPlayers() throws {
        var generator = SeededGenerator(seed: 42)
        var won = 0
        for _ in 0..<100 {
            var game = WhistGame(using: &generator)
            while game.result == nil {
                if game.turn.map({ $0 % 2 == 1 }) == true {
                    try game.play(#require(game.legalCards.randomElement(using: &generator)))
                } else {
                    try step(&game)
                }
            }
            won += game.tricks(forSide: 0)
        }
        #expect(won > 780, "More than 60 in every 100 tricks")
    }

    @Test func aGameInProgressIsSavedAndOpensAgain() async throws {
        let storage = FakeStorage()
        let first = WhistModel(storage: storage, pause: { _ in })
        await first.session.start()
        await first.session.settle()
        first.play(try #require(first.playableCards.first))
        await first.session.settle()
        let reopened = WhistModel(storage: storage, pause: { _ in })
        await reopened.session.start()
        #expect(reopened.game == first.game)
        #expect(reopened.session.notice == nil)
    }

    @Test func savedGamesThatDoNotAddUpAreRejected() {
        #expect(game(up: "2C").isConsistent)
        let deck = Card.deck
        #expect(!WhistGame(hands: [deck, [], [], []], upcard: deck[0], dealer: 0).isConsistent, "Uneven hands")
        #expect(!game(up: "2C", tricks: [5, 0]).isConsistent, "That game should have ended")
        #expect(!game(up: "2C", gamesWon: [2, 0]).isConsistent, "That rubber should have ended")
    }
}
