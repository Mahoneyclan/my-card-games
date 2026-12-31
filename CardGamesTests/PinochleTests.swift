// Checks Pinochle against the rulebook, pages 116–120.
import Testing
@testable import CardGames

@MainActor
struct PinochleTests {
    private func step(_ game: inout PinochleGame) throws {
        let move = try #require(PinochleModel.move(for: game))
        try move(&game)
    }

    /// "QS" is the first copy and "QS'" the second.
    private func pack(_ text: String) -> [Card] {
        text.split(separator: " ").map { word in
            var card = cards(word.filter { $0 != "'" })[0]
            card.copy = word.hasSuffix("'") ? 1 : 0
            return card
        }
    }

    /// Hearts are trumps, Ann deals and you lead. Anything not mentioned goes in the stock.
    private func game(you: String, ann: String, up: String = "AH", scores: [Int] = [0, 0]) -> PinochleGame {
        let hands = [pack(you), pack(ann)], up = pack(up)[0]
        return PinochleGame(hands: hands, stock: PinochleGame.deck.filter { !(hands.joined() + [up]).contains($0) }, upcard: up, dealer: 1, scores: scores)
    }

    @Test(arguments: [
        ("a sequence, and the marriage inside it", "AH 10H KH QH JH", [150, 40]),
        ("a marriage in another suit", "KC QC", [20]),
        ("a pinochle", "QS JD", [40]),
        ("four aces need every suit", "AC AD AS AS'", []),
        ("four kings", "KC KD KS KH", [80])
    ] as [(String, String, [Int])])
    func melds(why: String, hand: String, points: [Int]) {
        let found = PinochleMelds.available(hand: pack(hand), claimed: [], trumps: .hearts)
        #expect(found.map(\.kind.points) == points, "\(why)")
    }

    @Test func cardsCanBeUsedAgainOnlyWithANewCardAndForSomethingElse() throws {
        let hand = pack("AH 10H KH QH JH KC KD KS")
        let marriage = PinochleMeld(kind: .royalMarriage, cards: pack("KH QH"))
        let after = PinochleMelds.available(hand: hand, claimed: [marriage], trumps: .hearts)
        #expect(after.map(\.kind) == [.sequence, .kings], "A better meld of the same class, and one of another class")
        let sequence = PinochleMeld(kind: .sequence, cards: pack("AH 10H KH QH JH"))
        #expect(PinochleMelds.available(hand: hand, claimed: [sequence], trumps: .hearts).map(\.kind) == [.kings], "Not a lower one from the same cards")
        #expect(PinochleMelds.available(hand: hand + pack("QH'"), claimed: [sequence], trumps: .hearts).map(\.kind) == [.kings], "The king is still used up")
    }

    private static let you = "9C 9C' 10C JC QC KC AC 9D 10D JD QD KD", anns = "9S 10S JS QS KS AS 9S' 10S' JS' QS' KS' AS'"

    @Test(arguments: [
        ("the ten beats the king", "KC", "10C", true), ("the same card loses", "KC", "KC'", false),
        ("any trump beats another suit", "AC", "9H", true), ("another suit loses", "9C", "AD", false)
    ])
    func whoWins(why: String, led: String, answer: String, wins: Bool) {
        #expect(game(you: Self.you, ann: Self.anns).beats(pack(answer)[0], pack(led)[0]) == wins, "\(why)")
    }

    @Test func theFirstNineIsSwappedForTheTurnedUpCard() throws {
        var game = game(you: "9H 10C JC QC KC AC 9D 10D JD QD KD AD", ann: Self.anns)
        try game.play(pack("9D")[0])
        #expect(game.legalCards.count == 12, "Anything goes while there's a stock")
        try game.play(pack("9S")[0])
        game.collectTrick()
        #expect(game.phase == .melding && game.turn == 0)
        try game.showNine()
        #expect(game.hands[0].contains(pack("AH")[0]) && game.upcard == pack("9H")[0])
        #expect(game.meldPoints == [10, 0])
        try game.claim(try #require(game.availableMelds.first))
        #expect(game.availableMelds.isEmpty, "One meld a turn")
        game.draw()
        #expect(game.hands.map(\.count) == [12, 12] && game.stock.count == 21)
        #expect(game.isConsistent)
    }

    @Test func aNineTurnedUpScoresForTheDealer() {
        #expect(game(you: Self.you, ann: Self.anns, up: "9H").meldPoints == [0, 10])
    }

    @Test func wholeGamesAddUpAndThePlayOutFollowsItsRules() throws {
        var generator = SeededGenerator(seed: 6)
        for _ in 0..<15 {
            var game = PinochleGame(using: &generator)
            while game.phase != .gameOver {
                #expect(game.isConsistent)
                if game.isPlayOut, let led = game.trick.first, let turn = game.turn {
                    let following = game.hands[turn].filter { $0.suit == led.suit }
                    #expect(following.isEmpty || game.legalCards.allSatisfy { $0.suit == led.suit })
                    if led.suit == game.trumps, following.contains(where: { game.beats($0, led) }) {
                        #expect(game.legalCards.allSatisfy { game.beats($0, led) })
                    }
                }
                if let result = game.result {
                    #expect((240...260).contains(result.trickPoints.reduce(0, +)), "240 in the cards and 10 for the last trick, rounded")
                    game.startNextHand(using: &generator)
                } else {
                    try step(&game)
                }
            }
            let winner = try #require(game.winner)
            #expect(game.scores[winner] >= game.target && game.scores[1 - winner] < game.target)
        }
    }

    @Test func whenBothReachTheTargetTheyPlayOn() throws {
        var generator = SeededGenerator(seed: 8)
        var game = PinochleGame(using: &generator)
        game = PinochleGame(hands: game.hands, stock: game.stock, upcard: try #require(game.upcard), dealer: 0, scores: [990, 990])
        while game.result == nil { try step(&game) }
        #expect(game.scores.allSatisfy { $0 >= 1000 })
        #expect(game.target >= 1250)
        #expect((game.phase == .gameOver) == (game.scores.contains { $0 >= game.target }))
    }

    @Test func aGameInProgressIsSavedAndOpensAgain() async throws {
        let storage = FakeStorage()
        let first = PinochleModel(storage: storage, pause: { _ in })
        await first.session.start()
        await first.session.settle()
        first.play(try #require(first.playableCards.first))
        await first.session.settle()
        let reopened = PinochleModel(storage: storage, pause: { _ in })
        await reopened.session.start()
        #expect(reopened.game == first.game)
        #expect(reopened.session.notice == nil)
    }

    @Test func savedGamesThatDoNotAddUpAreRejected() {
        #expect(game(you: Self.you, ann: Self.anns).isConsistent)
        #expect(!game(you: Self.you, ann: "9S").isConsistent)
    }
}
