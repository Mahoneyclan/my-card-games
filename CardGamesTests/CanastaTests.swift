// Checks Canasta's rules and scoring (rulebook pages 50–55), the screen's choices and the computer players.
import Foundation
import Testing
@testable import CardGames

/// Deals named hands from the two packs, so the same card can appear twice.
@MainActor
struct CanastaTable {
    private var left = CanastaGame.deck

    mutating func take(_ text: String) -> [Card] {
        cards(text).map { wanted in
            guard let index = left.firstIndex(where: { $0.rank == wanted.rank && $0.suit == wanted.suit }) else {
                fatalError("Too many of \(wanted)")
            }
            return left.remove(at: index)
        }
    }

    /// You (seat 0) go first. Everyone else holds the hand given, or three quiet cards.
    static func game(mine: String, ann: String = "4C 6D 8S", ben: String = "4D 6S 8H", cam: String = "4H 6C 8D",
                     pile: String = "9C", next: String = "5C", sets: [[String]] = [[], []], redThrees: [String] = ["", ""],
                     stockCount: Int? = nil, scores: [Int] = [0, 0]) -> CanastaGame {
        var table = CanastaTable()
        let hands = [mine, ann, ben, cam].map { table.take($0) }
        let discards = table.take(pile), top = table.take(next)
        let down = sets.map { side in
            side.map { text in
                let cards = table.take(text)
                return CanastaSet(rank: cards.first { !$0.isWild }?.rank ?? .ace, cards: cards)
            }
        }
        let threes = redThrees.map { table.take($0) }
        let quiet = table.left.filter { !$0.isRedThree } // Unused red threes sit at the bottom of the stock.
        let stock = table.left.filter(\.isRedThree) + quiet + top
        var game = CanastaGame(hands: hands, stock: stockCount.map { Array(stock.suffix($0)) } ?? stock,
                               discards: discards, dealer: 3, scores: scores)
        game.sets = down
        game.redThrees = threes
        game.hasOpened = down.map { !$0.isEmpty }
        return game
    }
}

@MainActor
struct CanastaGameTests {
    /// Cards from your hand by name.
    private func mine(_ text: String, in game: CanastaGame) throws -> [Card] {
        var hand = game.hands[0]
        return try cards(text).map { wanted in
            let index = try #require(hand.firstIndex { $0.rank == wanted.rank && $0.suit == wanted.suit })
            return hand.remove(at: index)
        }
    }

    @Test(arguments: 0..<20) func dealsElevenWithNoRedThrees(seed: Int) {
        var generator = SeededGenerator(seed: UInt64(seed))
        let game = CanastaGame(using: &generator)
        #expect(game.hands.map(\.count) == [11, 11, 11, 11])
        #expect(!game.hands.joined().contains { $0.isRedThree })
        #expect(game.discards.last.map { $0.isWild || $0.isRedThree } == false)
        #expect(game.isConsistent)
    }

    @Test(arguments: [
        ("KC KD KH", nil), ("KC KD 2H", nil), ("KC KD 2H 2D Joker", nil), ("3C 3S 3S", nil),
        ("KC KD", "A set needs at least three cards"),
        ("KC 2D 2H", "A set needs at least two cards that aren't wild"),
        ("KC KD KH QC", "A set is cards of one rank, plus wild cards"),
        ("KC KD 2H 2D 2S Joker", "A set can hold three wild cards at most"),
        ("3C 3S 2H", "Black 3s can't be mixed with wild cards")
    ] as [(String, String?)])
    func setRules(text: String, problem: String?) throws {
        let set = cards(text)
        #expect(CanastaSet(rank: set[0].rank, cards: set).problem == problem)
    }

    @Test(arguments: [(-5, 15), (0, 50), (1495, 50), (1500, 90), (2995, 90), (3000, 120)])
    func firstSetsMinimum(score: Int, needed: Int) {
        #expect(CanastaGame.openingMinimum(score: score) == needed)
    }

    @Test func firstSetsMustReachTheMinimumBeforeDiscarding() throws {
        var game = CanastaTable.game(mine: "KC KD KH QC QD QS 7C 7D")
        try game.drawFromStock()
        try game.lay(mine("KC KD KH", in: game))
        #expect(game.opening?.points == 30)
        #expect(throws: CanastaGame.MoveError.notAllowed("Your side's first sets need 50 points. These have 30")) {
            try game.discard(mine("7C", in: game)[0])
        }
        try game.lay(mine("QC QD QS", in: game))
        try game.discard(mine("7C", in: game)[0])
        #expect(game.hasOpened == [true, false])
        #expect(game.turn == 1)
        #expect(game.isConsistent)
    }

    @Test func setsCanBeTakenBackUntilTheDiscard() throws {
        var game = CanastaTable.game(mine: "KH QC QD QS 7C", sets: [["KC KD KS"], []])
        try game.drawFromStock()
        try game.lay(mine("KH", in: game))
        try game.lay(mine("QC QD QS", in: game))
        game.takeBack(.king)
        #expect(game.sets[0].first?.cards.count == 3)
        game.takeBack(.queen)
        #expect(game.sets[0].map(\.rank) == [.king])
        #expect(game.hands[0].count == 6)
        #expect(game.isConsistent)
    }

    @Test func redThreeIsLaidDownAndReplaced() throws {
        var game = CanastaTable.game(mine: "KC 7C 8C", next: "9D 3H")
        try game.drawFromStock()
        #expect(game.redThrees[0].count == 1)
        #expect(game.drawn.map(\.name) == ["9 of diamonds"])
    }

    // MARK: The discard pile

    /// Whether these cards can take the pile when your side has kings down.
    @Test(arguments: [
        ("joins a set", "KS", "", true), ("natural pair", "9S", "9C 9D", true), ("one card and a wild", "9S", "9C 2D", true),
        ("nothing matching", "9S", "7C 7D", false), ("black 3 on top", "3S", "3C 3C", false),
        ("frozen: can't join a set", "2H KS", "", false), ("frozen: a wild card won't do", "2H 9S", "9C 2D", false),
        ("frozen by a red 3: a wild card won't do", "3H 9S", "9C 2D", false),
        ("frozen: natural pair", "2H 9S", "9C 9D", true), ("wild on top: natural pair", "2H", "9C 9D", true),
        ("wild on top: needs a pair", "2H", "9C 2D", false)
    ])
    func takingThePile(why: String, pile: String, using: String, isAllowed: Bool) throws {
        var game = CanastaTable.game(mine: "9C 9D 2D 7C 7D 3C 3C", pile: "8C " + pile, sets: [["KC KD KH"], []])
        let using = try mine(using, in: game)
        if isAllowed {
            try game.takePile(using: using)
            #expect(game.discards.isEmpty, "\(why)")
            #expect(game.phase == .meld, "\(why)")
            #expect(game.hands[0].contains { $0.rank == .eight }, "\(why)")
            #expect(game.isConsistent, "\(why)")
        } else {
            #expect(throws: CanastaGame.MoveError.self, "\(why)") { try game.takePile(using: using) }
        }
    }

    @Test func firstSetsCanUseTheTopDiscardButNotTheRestOfThePile() throws {
        // Aces 20 + 20 + 20 is 60, which is enough. Three nines are only 30.
        var enough = CanastaTable.game(mine: "AC AD 7C 8C", pile: "9H AS")
        try enough.takePile(using: mine("AC AD", in: enough))
        #expect(enough.hasOpened[0])
        #expect(enough.laidThisTurn.isEmpty) // They can't be taken back now.
        var short = CanastaTable.game(mine: "9C 9D KC KD KH 7C 8C", pile: "AH 9S")
        #expect(throws: CanastaGame.MoveError.self) { try short.takePile(using: mine("9C 9D", in: short)) }
        try short.lay(mine("KC KD KH", in: short))
        try short.takePile(using: mine("9C 9D", in: short))
        #expect(short.sets[0].count == 2)
        #expect(short.isConsistent)
    }

    // MARK: Going out and scoring

    @Test func cannotGoOutWithoutACanasta() throws {
        var game = CanastaTable.game(mine: "QC QD QS", sets: [["KC KD KH"], []])
        try game.drawFromStock()
        #expect(throws: CanastaGame.MoveError.self) { try game.lay(mine("QC QD QS", in: game)) }
    }

    @Test func blackThreesOnlyWhenGoingOut() throws {
        let canasta = "KC KD KH KS KC KD KH"
        var early = CanastaTable.game(mine: "3C 3S 3S 7C 8C", sets: [[canasta], []])
        try early.drawFromStock()
        #expect(throws: CanastaGame.MoveError.self) { try early.lay(mine("3C 3S 3S", in: early)) }
        var last = CanastaTable.game(mine: "3C 3S 3S", sets: [[canasta], []])
        try last.drawFromStock()
        try last.lay(mine("3C 3S 3S", in: last))
        try last.discard(last.hands[0][0])
        #expect(last.result?.wentOut == 0)
    }

    /// You go out with a natural canasta of kings (70 + 500), a mixed one of fives (5 × 5 + 20 + 20 + 300) and one
    /// red 3. You hadn't laid cards before, so going out is worth 200. Ben holds 4, 6 and 8: 20 off.
    /// Ann and Cam laid nothing, so their red 3 counts against them, with 20 each left in hand.
    @Test func scoring() throws {
        var game = CanastaTable.game(mine: "KH", next: "9D", sets: [["KC KD KS KC KD KH", "5D 5H 5S 5D 5H 2C 2D"], []],
                                     redThrees: ["3H", "3D"])
        try game.drawFromStock()
        try game.lay(mine("KH", in: game))
        try game.discard(game.hands[0][0])
        let result = try #require(game.result)
        #expect(result.isConcealed)
        #expect(result.sides.map(\.total) == [570 + 365 + 100 + 200 - 20, -100 - 40])
        #expect(game.scores == [1215, -140])
        #expect(game.phase == .handOver)
    }

    @Test func allFourRedThreesCountDouble() {
        let set = CanastaSet(rank: .king, cards: cards("KC KD KH"))
        #expect(CanastaSideScore(sets: [set], redThreeCount: 4, goingOut: 0, left: []).total == 830)
        #expect(CanastaSideScore(sets: [], redThreeCount: 4, goingOut: 0, left: []).total == -800)
    }

    @Test func handEndsWhenTheStockIsEmptyAndThePileCannotBeTaken() throws {
        var game = CanastaTable.game(mine: "7C 8C 9H", next: "QC", stockCount: 1)
        try game.drawFromStock()
        try game.discard(mine("7C", in: game)[0])
        #expect(game.phase == .handOver)
        #expect(game.result?.wentOut == nil)
    }

    @Test func emptyStockStillLetsThePileBeTakenOrTheHandEnd() throws {
        var game = CanastaTable.game(mine: "7C 8C 9H", ann: "7D 7H 6D 8S", next: "QC", sets: [[], ["KC KD KH"]], stockCount: 1)
        try game.drawFromStock()
        try game.discard(mine("7C", in: game)[0])
        #expect(game.phase == .draw)
        #expect(game.turn == 1)
        try game.endHand()
        #expect(game.phase == .handOver)
    }

    @Test(arguments: [([5200, 5100], 0), ([5000, 5300], 1), ([5000, 5000], nil), ([4995, 100], nil)] as [([Int], Int?)])
    func winningSide(scores: [Int], winner: Int?) {
        #expect(CanastaTable.game(mine: "7C", scores: scores).winningSide == winner)
    }

    // MARK: Playing whole games

    /// Computer players in every seat. Every move is legal, no card goes missing, and the game finishes.
    @Test(arguments: 0..<6) func computerPlayersFinishAGame(seed: Int) throws {
        var generator = SeededGenerator(seed: UInt64(seed))
        var game = CanastaGame(using: &generator)
        for _ in 0..<10_000 where game.phase != .gameOver {
            if game.phase == .handOver {
                game.startNextHand(using: &generator)
            } else {
                let move = try #require(CanastaModel.move(for: game))
                try move(&game)
            }
            #expect(game.isConsistent)
        }
        #expect(game.phase == .gameOver)
    }

    @Test func computerWontFeedTheOtherSidesSets() throws {
        let game = CanastaTable.game(mine: "KS 9C QC QD", sets: [[], ["KC KD KH"]])
        #expect(CanastaComputerPlayer.chooseDiscard(game.turnView)?.rank == .nine)
    }

    // MARK: The screen's choices

    @Test func aMoveThatIsNotAllowedSaysWhyAndKeepsTheCardsLifted() async throws {
        let storage = FakeStorage()
        try await storage.save(CanastaTable.game(mine: "KC KD QH 7C 8C"), name: "canasta")
        let model = CanastaModel(storage: storage, pause: { _ in })
        await model.session.start()
        model.draw()
        for card in try mine("KC KD QH", in: #require(model.game)) { model.lift(card) }
        model.makeSet()
        #expect(model.hint == "A set is cards of one rank, plus wild cards")
        #expect(model.lifted.count == 3)
        #expect(model.session.notice == nil)
    }

    @Test func afterYourDiscardTheOthersPlayAndItIsYourTurnAgain() async throws {
        let storage = FakeStorage()
        try await storage.save(CanastaTable.game(mine: "KC QH 7C 8C"), name: "canasta")
        let model = CanastaModel(storage: storage, pause: { _ in })
        await model.session.start()
        model.draw()
        model.lift(try mine("7C", in: #require(model.game))[0])
        model.discard()
        await model.session.settle()
        #expect(model.turnGame?.phase == .draw)
        #expect(model.lifted.isEmpty)
    }
}
