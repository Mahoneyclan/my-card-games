// Checks a game runs, saves and comes back properly.
import Foundation
import Testing
@testable import CardGames

@MainActor
struct HeartsModelTests {
    private func model(_ storage: any GameStorage) -> HeartsModel {
        HeartsModel(storage: storage, pause: { _ in })
    }

    @Test func computerPlaysUntilYourTurnAndGameIsSaved() async throws {
        let storage = FakeStorage()
        let first = model(storage)
        await first.session.start()
        await first.session.settle()
        #expect(first.game?.turn == HeartsModel.person)
        first.play(try #require(first.playableCards.first))
        await first.session.settle()

        let reopened = model(storage)
        await reopened.session.start()
        #expect(reopened.game == first.game)
        #expect(reopened.game?.collected.isEmpty == false || reopened.game?.trick.cards.isEmpty == false)
        #expect(reopened.session.notice == nil)
    }

    @Test func theVersionChosenForANewGameIsTheOneThatOpensNextTime() async {
        let storage = FakeStorage()
        let first = model(storage)
        await first.session.start()
        #expect(first.game?.variant == .basic)
        first.newGame(.blackLady)
        await first.session.settle()
        #expect(first.game?.variant == .blackLady)

        let reopened = model(storage)
        await reopened.session.start()
        #expect(reopened.game?.variant == .blackLady)
    }

    @Test func ignoresACardYouCannotPlay() async throws {
        let model = model(FakeStorage())
        await model.session.start()
        await model.session.settle()
        let before = try #require(model.game)
        let notMine = try #require(before.hands[1].first)
        model.play(notMine)
        await model.session.settle()
        #expect(model.game == before)
    }

    @Test func savedGameThatDoesNotAddUpIsReplacedAndSaysSo() async throws {
        let storage = FakeStorage()
        let broken = HeartsGame(variant: .basic, hands: [cards("2C"), cards("2C"), [], []], dealer: 0)
        try await storage.save(broken, name: "hearts")
        let model = model(storage)
        await model.session.start()
        #expect(model.session.notice != nil)
        #expect(model.game?.isConsistent == true)
    }

    @Test func saysWhenSavingFailsButKeepsPlaying() async {
        let model = model(FakeStorage(fails: true))
        await model.session.start()
        await model.session.settle()
        #expect(model.session.notice != nil)
        #expect(model.game?.turn == HeartsModel.person)
    }

    @Test func fileStorageKeepsGamesApartAndRejectsDamage() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) } // Test clean-up only.
        let storage = FileGameStorage(folder: folder)
        #expect(try await storage.load([Int].self, name: "a") == nil)
        try await storage.save([1], name: "a")
        try await storage.save([2], name: "b")
        #expect(try await storage.load([Int].self, name: "a") == [1])
        try Data("not a game".utf8).write(to: folder.appending(path: "a.json"))
        await #expect(throws: DecodingError.self) { try await storage.load([Int].self, name: "a") }
    }

    /// Changing version asks first once there's something to lose.
    @Test func aGameIsUntouchedUntilYouPlayACard() async throws {
        let model = HeartsModel(storage: FakeStorage(), pause: { _ in })
        await model.session.start()
        await model.session.settle()
        #expect(model.game?.isUntouched(by: HeartsModel.person) == true)
        model.play(try #require(model.playableCards.first))
        #expect(model.game?.isUntouched(by: HeartsModel.person) == false)
    }
}
