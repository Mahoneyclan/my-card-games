// Checks wins and losses are counted once, kept apart for each game, and survive closing the app.
import Testing
@testable import CardGames

@MainActor
struct RecordTests {
    @Test(arguments: [([0], GameOutcome.won), ([0, 2], .tied), ([1], .lost), ([1, 3], .lost)])
    func outcomeForThePersonPlaying(winners: [Int], expected: GameOutcome) {
        #expect(GameOutcome(winners: winners) == expected)
        #expect(GameOutcome(winners: []) == nil)
    }

    @Test func countsStreaksAndTies() {
        var record = GameRecord()
        #expect(record.summary == nil)
        for outcome in [GameOutcome.won, .won, .won, .lost, .won, .tied, .won, .won] { record.count(outcome) }
        #expect([record.won, record.lost, record.tied, record.played] == [6, 1, 1, 8])
        #expect([record.streak, record.bestStreak] == [2, 3])
        #expect(record.summary == "Won 6 of 8")
        #expect(record.fullSummary == "Your record: won 6 of 8. 2 wins in a row!")
        #expect(record.isConsistent)
    }

    @Test func recordsAreKeptApartAndOpenAgain() async {
        let storage = FakeStorage()
        let first = RecordBook(storage: storage)
        await first.count(.won, for: .hearts)
        await first.count(.lost, for: .blackLady)
        let reopened = RecordBook(storage: storage)
        await reopened.count(.won, for: .hearts) // Straight away, before anything else has opened the file.
        #expect(reopened.record(for: .hearts).won == 2)
        #expect(reopened.record(for: .blackLady).lost == 1)
        await reopened.reset()
        let afterReset = RecordBook(storage: storage)
        await afterReset.open()
        #expect(afterReset.records.isEmpty)
        #expect(afterReset.notice == nil)
    }

    @Test func damagedScoresStartAgainWithAMessage() async throws {
        let storage = FakeStorage()
        try await storage.save(["hearts": ["won": -3, "lost": 0, "tied": 0, "streak": 0, "bestStreak": 0]], name: "records")
        let book = RecordBook(storage: storage)
        await book.open()
        #expect(book.records.isEmpty)
        #expect(book.notice != nil)
    }

    /// Plays Oh Hell to the end through the same session the app uses, then closes and opens the app on the result.
    @Test func aFinishedGameCountsOnceEvenAfterReopening() async throws {
        let storage = FakeStorage()
        let records = RecordBook(storage: storage)
        let model = OhHellModel(storage: storage, records: records, pause: { _ in })
        await model.session.start()
        await model.session.settle()
        while model.game?.phase != .gameOver {
            #expect(records.record(for: .ohHell).played == 0, "Not counted before the game is over")
            if model.game?.phase == .handOver {
                model.nextHand()
            } else {
                let move = try #require(model.game.flatMap(OhHellModel.move))
                model.session.perform(move)
            }
            await model.session.settle()
        }
        #expect(records.record(for: .ohHell).played == 1)

        let laterRecords = RecordBook(storage: storage)
        let reopened = OhHellModel(storage: storage, records: laterRecords, pause: { _ in })
        await reopened.session.start()
        await reopened.session.settle()
        await laterRecords.open()
        #expect(reopened.game?.phase == .gameOver)
        #expect(laterRecords.record(for: .ohHell).played == 1)

        reopened.session.newGame()
        await reopened.session.settle()
        #expect(laterRecords.record(for: .ohHell).played == 1, "An unfinished game doesn't count")
    }

    /// Every game must say how it ended, and only at the end.
    @Test func everyGameReportsItsOutcome() throws {
        var generator = SeededGenerator(seed: 3)
        func finish<Game: CardGame>(_ start: Game, move: (Game) -> ((inout Game) throws -> Void)?,
                                    nextHand: (inout Game) -> Void) throws {
            var game = start, steps = 0
            while game.outcome == nil {
                steps += 1
                try #require(steps < 50_000, "\(game.kind) never ended")
                if let move = move(game) { try move(&game) } else { nextHand(&game) }
            }
            #expect(move(game) == nil, "\(game.kind) should be over")
        }
        try finish(GinRummyGame(using: &generator), move: GinRummyModel.move) { $0.startNextHand(using: &generator) }
        try finish(FiveHundredGame(using: &generator), move: FiveHundredModel.move) { $0.startNextHand(using: &generator) }
        try finish(EuchreGame(using: &generator), move: EuchreModel.move) { $0.startNextHand(using: &generator) }
        try finish(CanastaGame(using: &generator), move: CanastaModel.move) { $0.startNextHand(using: &generator) }
        try finish(WhistGame(using: &generator), move: WhistModel.move) { $0.startNextHand(using: &generator) }
    }
}
