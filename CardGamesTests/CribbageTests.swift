// Checks Cribbage against the standard published rules for two players.
import Testing
@testable import CardGames

@MainActor
struct CribbageTests {
    private func step(_ game: inout CribbageGame) throws {
        let move = try #require(CribbageModel.move(for: game))
        try move(&game)
    }

    @Test(arguments: [
        ("the best hand there is", "5C 5D 5S JH", "5H", false, 29),
        ("four fifteens and a pair", "KC JD 5S 5H", "2C", false, 10),
        ("a double run", "6C 7D 7S 8H", "KD", false, 12),
        ("a run of four counts once", "2C 3D 4S 5H", "KD", false, 8),
        ("a run of five", "2C 3D 4S 5H", "6D", false, 9),
        ("ace is low, so no run", "QC KD AS 2H", "7D", false, 0),
        ("a flush in the hand", "2H 4H 6H 8H", "KS", false, 4),
        ("a flush with the starter", "2H 4H 6H 8H", "KH", false, 5),
        ("four of a suit in the crib is nothing", "2H 4H 6H 8H", "KS", true, 0),
        ("five of a suit in the crib", "2H 4H 6H 8H", "KH", true, 5),
        ("four of a kind", "9C 9D 9S 9H", "KD", false, 12),
        ("the jack matching the starter", "2C 4D 8S JH", "QH", false, 1)
    ])
    func countingAHand(why: String, hand: String, starter: String, isCrib: Bool, points: Int) {
        #expect(CribbageScore.hand(cards(hand), starter: cards(starter)[0], isCrib: isCrib).total == points, "\(why)")
    }

    @Test(arguments: [
        ("fifteen", "7C 8D", 2),
        ("fifteen and a run", "4C 5D 6S", 5),
        ("a pair", "8C 8D", 2),
        ("three in a row", "4C 4D 4S", 6),
        ("four in a row", "4C 4D 4S 4H", 12),
        ("a pair with something between is nothing", "4C 9D 4S", 0),
        ("a 10 and a queen are not a pair", "10C QD", 0),
        ("a run in any order", "4C 2D 3S 5H 6C", 5),
        ("a run after another card", "KC 4D 2S 3H", 3),
        ("thirty-one", "KC QD 5S 6H", 2)
    ])
    func scoringInThePlay(why: String, round: String, points: Int) {
        #expect(CribbageScore.play(cards(round)).total == points, "\(why)")
    }

    /// You deal, so Ann leads. The first two cards of each hand go in the crib.
    private func game(you: String, ann: String, cut: String, scores: [Int] = [0, 0]) throws -> CribbageGame {
        var game = CribbageGame(hands: [cards(you), cards(ann)], cutCard: cards(cut)[0], dealer: 0, scores: scores)
        try game.discard(Array(cards(you).prefix(2)))
        try game.discard(Array(cards(ann).prefix(2)))
        return game
    }

    @Test func aGoLetsTheOtherPlayerCarryOnAndScoresOne() throws {
        var game = try game(you: "AC AD 2C KD KS 9H", ann: "AS AH KC QD 9C 8D", cut: "7H")
        for card in ["KC", "KD", "QD"] { try game.play(cards(card)[0]) }
        #expect(game.total == 30)
        #expect(game.phase == .roundOver, "Neither can play")
        #expect(game.scores == [2, 1], "A pair of kings for you, and Ann played the last card")
        game.startNextRound()
        #expect(game.turn == 0 && game.total == 0)
        for card in ["KS", "9C"] { try game.play(cards(card)[0]) }
        #expect(game.total == 19)
        try game.play(cards("9H")[0])
        #expect(game.scores == [4, 1], "A pair of nines")
        #expect(game.passed == 1 && game.turn == 0, "Ann can't add 8 to 28, so you play again")
        try game.play(cards("2C")[0])
        #expect(game.scores == [5, 1], "And one for the last card")
    }

    @Test func thirtyOneScoresTwoWithNothingExtraForTheLastCard() throws {
        var game = try game(you: "2C 2D KD 6S 3H 3D", ann: "2S 2H KC 5D 8C 8D", cut: "9H")
        for card in ["KC", "KD", "5D"] { try game.play(cards(card)[0]) }
        try game.play(cards("6S")[0])
        #expect(game.scores[0] == 2 + 2, "A pair of kings, then thirty-one")
        #expect(game.phase == .roundOver)
    }

    @Test func aJackTurnedUpScoresForTheDealer() throws {
        #expect(try game(you: "2C 2D KD 6S 3H 3D", ann: "2S 2H KC 5D 8C 8D", cut: "JH").scores == [2, 0])
        let won = try game(you: "2C 2D KD 6S 3H 3D", ann: "2S 2H KC 5D 8C 8D", cut: "JH", scores: [119, 0])
        #expect(won.phase == .gameOver && won.outcome == .won)
        #expect(won.isConsistent)
    }

    @Test func countingStopsAsSoonAsSomebodyWins() throws {
        var generator = SeededGenerator(seed: 4)
        for _ in 0..<20 {
            var game = CribbageGame(using: &generator)
            while game.phase != .gameOver {
                #expect(game.isConsistent)
                if game.phase == .handOver { game.startNextHand(using: &generator) } else { try step(&game) }
            }
            #expect(game.isConsistent)
            #expect(game.scores.count { $0 == 121 } == 1)
        }
    }

    @Test func keepsAGoodHandAndNeverSeesHiddenCards() throws {
        let game = CribbageGame(hands: [cards("5C 5D 5S JH KD 2S"), cards("AC 3C 6D 7S 9H 10H")], cutCard: cards("8C")[0], dealer: 1)
        let view = try #require(game.turnView)
        #expect(view.unseen.count == 46)
        #expect(!CribbageComputerPlayer.chooseDiscards(view).contains { $0.rank == .five })
    }

    @Test func aGameInProgressIsSavedAndOpensAgain() async throws {
        let storage = FakeStorage()
        let first = CribbageModel(storage: storage, pause: { _ in })
        await first.session.start()
        for card in try #require(first.game).hands[0].prefix(2) { first.tap(card) }
        first.discard()
        await first.session.settle()
        let reopened = CribbageModel(storage: storage, pause: { _ in })
        await reopened.session.start()
        #expect(reopened.game == first.game)
        #expect(reopened.game?.kept[0].count == 4)
        #expect(reopened.session.notice == nil)
    }

    @Test func savedGamesThatDoNotAddUpAreRejected() {
        #expect(!CribbageGame(hands: [cards("2C"), cards("2C")], cutCard: cards("3C")[0], dealer: 0).isConsistent)
    }
}
