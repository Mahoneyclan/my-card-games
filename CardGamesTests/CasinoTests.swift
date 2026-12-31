// Checks Casino against the rulebook, pages 56–60.
import Testing
@testable import CardGames

@MainActor
struct CasinoTests {
    private func step(_ game: inout CasinoGame) throws {
        let move = try #require(CasinoModel.move(for: game))
        try move(&game)
    }

    /// Ann deals, so you go first. Anything not mentioned is in the stock.
    private func game(you: String, ann: String = "QC QD KC KD", table: String, scores: [Int] = [0, 0]) -> CasinoGame {
        let hands = [cards(you), cards(ann)], loose = cards(table)
        return CasinoGame(hands: hands, loose: loose, stock: Card.deck.filter { !(hands.joined() + loose).contains($0) }, dealer: 1, scores: scores)
    }

    private func move(_ card: String, _ kind: CasinoMove.Kind, _ loose: String = "", builds: Set<Int> = []) -> CasinoMove {
        CasinoMove(card: cards(card)[0], kind: kind, loose: Set(cards(loose)), builds: builds)
    }

    @Test(arguments: [
        ("a pair", "7S", "7D", true), ("a group that adds up", "9H", "2D 3C 4C", true),
        ("a pair and a group", "9H", "9D 2D 3C 4C", true), ("a group that doesn't add up", "9H", "2D 3C", false),
        ("an ace counts one", "10S", "AC 9D", true), ("one queen", "QH", "QS", true),
        ("not two queens", "QH", "QS QC", false), ("all three queens", "QH", "QS QC QD", true),
        ("court cards have no number", "10S", "KC", false), ("nothing", "9H", "", false)
    ])
    func taking(why: String, card: String, table: String, isAllowed: Bool) {
        #expect(CasinoRules.canTake(cards(card)[0], loose: Set(cards(table)), builds: []) == isAllowed, "\(why)")
    }

    @Test func theBestACardCanTake() throws {
        let take = try #require(CasinoRules.bestTake(by: cards("9H")[0], loose: cards("2D 3C 4C 9D 5H KC"), builds: []))
        #expect(take.loose == Set(cards("2D 3C 4C 9D")))
        let spade = try #require(CasinoRules.bestTake(by: cards("9H")[0], loose: cards("2D 3C 4C 5S"), builds: []))
        #expect(spade.loose == Set(cards("4C 5S")), "A spade is worth more than an extra card")
        #expect(CasinoRules.bestTake(by: cards("QH")[0], loose: cards("QS QC"), builds: [])?.loose.count == 1)
    }

    /// The book's own examples: 4 on a 3 makes 7, an ace raises it to 8, and a 2 and 6 make it a multiple build.
    @Test func buildingRaisingAndMakingItMultiple() throws {
        var game = game(you: "4H 7D 6H 8C", ann: "AH 8S KC KD", table: "3C 2D 6C 10S")
        #expect(!game.isAllowed(move("4H", .build(value: 10), "6C")), "There's no 10 in your hand")
        try game.play(move("4H", .build(value: 7), "3C"))
        #expect(game.builds == [CasinoBuild(value: 7, groups: game.builds[0].groups, owner: 0)])
        #expect(game.isAllowed(move("AH", .build(value: 8), builds: [0])))
        try game.play(move("AH", .build(value: 8), "2D 6C", builds: [0]))
        #expect(game.builds.count == 1 && game.builds[0].value == 8 && game.builds[0].groups.count == 2 && game.builds[0].owner == 1)
        #expect(game.isConsistent)
        #expect(game.isAllowed(move("8C", .take, builds: [0])), "Anyone with an 8 can take it")
        #expect(!game.isAllowed(move("7D", .take, builds: [0])), "It isn't a 7 any more")
    }

    @Test func aMultipleBuildCannotBeRaised() throws {
        var game = game(you: "5H 8D 6H 9C", ann: "AH 9S KC KD", table: "3C 8C 2D 10S")
        try game.play(move("5H", .build(value: 8), "3C 8C"))
        #expect(game.builds[0].groups.count == 2)
        #expect(!game.isAllowed(move("AH", .build(value: 9), builds: [0])))
    }

    @Test func whoeverOwnsABuildMustDealWithIt() throws {
        var game = game(you: "4H 7D 6H KS", ann: "QC QD KC KD", table: "3C 2D 9C 10S")
        try game.play(move("4H", .build(value: 7), "3C"))
        try game.play(move("QC", .leave))
        #expect(!game.isAllowed(move("6H", .leave)), "You can't just leave a card")
        #expect(!game.isAllowed(move("7D", .leave)))
        #expect(game.isAllowed(move("7D", .take, builds: [0])))
    }

    @Test func takingEverythingIsASweep() throws {
        var game = game(you: "9H 7D 6H KS", table: "2D 3C 4C 9D")
        try game.play(move("9H", .take, "2D 3C 4C 9D"))
        #expect(game.sweeps == [1, 0])
        #expect(game.captured[0].count == 5)
    }

    @Test func wholeGamesAddUp() throws {
        var generator = SeededGenerator(seed: 2)
        for _ in 0..<15 {
            var game = CasinoGame(using: &generator)
            while game.phase != .gameOver {
                #expect(game.isConsistent)
                guard game.phase == .handOver else {
                    try step(&game)
                    continue
                }
                #expect(game.captured.map(\.count).reduce(0, +) == 52)
                let points = [game.points(for: 0), game.points(for: 1)]
                #expect(points.reduce(0) { $0 + $1.aces + $1.bigCasino + $1.littleCasino + $1.spades } == 8, "Four aces, big casino, little casino and spades")
                #expect(points.filter { $0.cards == 3 }.count <= 1)
                game.startNextHand(using: &generator)
            }
            #expect(game.isConsistent)
            #expect(try game.scores[#require(game.winner)] >= 21)
        }
    }

    @Test func liftingACardPicksTheBestItCanTake() async throws {
        let model = CasinoModel(storage: FakeStorage(), pause: { _ in })
        await model.session.start()
        await model.session.settle()
        let game = try #require(model.game), card = try #require(game.hands[0].first)
        model.lift(card)
        #expect(model.pickedLoose == (CasinoRules.bestTake(by: card, loose: game.loose, builds: game.builds)?.loose ?? []))
        #expect(!model.moves.isEmpty || !game.builds.isEmpty)
        model.lift(card)
        #expect(model.lifted == nil && model.pickedLoose.isEmpty)
    }

    @Test func aGameInProgressIsSavedAndOpensAgain() async throws {
        let storage = FakeStorage()
        let first = CasinoModel(storage: storage, pause: { _ in })
        await first.session.start()
        await first.session.settle()
        let move = try #require(first.game?.turnView?.moves.first)
        first.play(move)
        await first.session.settle()
        let reopened = CasinoModel(storage: storage, pause: { _ in })
        await reopened.session.start()
        #expect(reopened.game == first.game)
        #expect(reopened.session.notice == nil)
    }

    @Test func savedGamesThatDoNotAddUpAreRejected() {
        #expect(game(you: "4H 7D 6H KS", table: "3C 2D 9C 10S").isConsistent)
        #expect(!game(you: "4H 7D 6H", table: "3C 2D 9C 10S").isConsistent)
    }
}
