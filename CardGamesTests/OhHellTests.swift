// Checks Oh Hell against the rulebook, pages 114–115, and that the computer bids and plays sensibly.
import Testing
@testable import CardGames

@MainActor
struct OhHellTests {
    private func game(_ hands: [String], up: String? = nil, dealer: Int = 3, bids: [Int] = []) throws -> OhHellGame {
        var game = OhHellGame(hands: hands.map(cards), upcard: up.map { cards($0)[0] }, dealer: dealer)
        for bid in bids { try game.bid(bid) }
        return game
    }

    /// The next automatic move, with the computer choosing for whoever's turn it is.
    private func step(_ game: inout OhHellGame) throws {
        let move = try #require(OhHellModel.move(for: game))
        try move(&game)
    }

    @Test func thirteenHandsGrowByOneCardAndTheLastHasNoTrumps() throws {
        var generator = SeededGenerator(seed: 1)
        var game = OhHellGame(using: &generator)
        let firstDealer = game.dealer
        for number in 1...13 {
            #expect(game.hands.map(\.count) == Array(repeating: number, count: 4))
            #expect((game.trumps == nil) == (number == 13))
            #expect(game.dealer == (firstDealer + number - 1) % 4)
            let before = game.scores
            while game.phase != .handOver && game.phase != .gameOver {
                #expect(game.isConsistent)
                try step(&game)
            }
            #expect(game.isConsistent)
            #expect(game.tricksWon.reduce(0, +) == number)
            #expect(game.scores == zip(before, game.handScores).map(+))
            if number < 13 { game.startNextHand(using: &generator) }
        }
        #expect(game.phase == .gameOver)
        #expect(!game.winners.isEmpty)
        #expect(game.winners.allSatisfy { game.scores[$0] == game.scores.max() })
    }

    @Test func dealerBidsFirstAndTheirLeftLeads() throws {
        var game = try game(["AS 2S", "KS 3S", "QS 4S", "JS 5S"], up: "2H", dealer: 2)
        #expect(game.turn == 2)
        #expect(throws: OhHellGame.MoveError.self) { try game.bid(3) }
        #expect(throws: OhHellGame.MoveError.self) { try game.bid(-1) }
        #expect(throws: OhHellGame.MoveError.self, "No cards before the bidding is done") { try game.play(cards("QS")[0]) }
        for seat in [2, 3, 0, 1] {
            #expect(game.turn == seat)
            try game.bid(seat == 1 ? 2 : 0)
        }
        #expect(game.phase == .playing)
        #expect(game.turn == 3)
    }

    /// Everyone plays their only card, and seat 0 leads. Nobody bids.
    @Test(arguments: [
        ("the highest card of the suit led", ["9S", "KS", "AD", "10S"], "2H", 1),
        ("the highest trump", ["AS", "2H", "KS", "3H"], "5H", 3),
        ("no trumps when nothing is turned up", ["2S", "AH", "AD", "AC"], nil, 0),
        ("jacks have no special rank", ["QH", "JH", "JD", "2S"], "5H", 0)
    ])
    func winsTheTrick(why: String, hands: [String], up: String?, winner: Int) throws {
        var game = try game(hands, up: up, bids: [0, 0, 0, 0])
        for hand in hands { try game.play(cards(hand)[0]) }
        #expect(game.winningSeat == winner, "\(why)")
    }

    @Test func mustFollowSuitIfYouCan() throws {
        var game = try game(["AS 2S", "KS 3H", "3D 4H", "JS 5S"], up: "2H", bids: [0, 0, 0, 0])
        try game.play(cards("2S")[0])
        #expect(throws: OhHellGame.MoveError.self, "No trumping while holding the suit") { try game.play(cards("3H")[0]) }
        try game.play(cards("KS")[0])
        #expect(Set(game.legalCards) == Set(cards("3D 4H")), "Out of the suit: trump or throw away")
    }

    /// Seat 0 wins both tricks. Seat 3 deals, so the bids are for seats 3, 0, 1 and 2.
    @Test func onlyAnExactBidScores() throws {
        var game = try game(["AS KS", "2S 3S", "4S 5S", "6S 7S"], up: "2H", bids: [0, 2, 1, 0])
        while game.phase != .handOver {
            if game.phase == .trickComplete { game.collectTrick() } else { try game.play(#require(game.legalCards.first)) }
        }
        #expect(game.tricksWon == [2, 0, 0, 0])
        #expect(game.handScores == [12, 0, 10, 10])
        #expect(game.scores == game.handScores)
    }

    @Test(arguments: [
        ("wins with the smallest card that will do", "4S 9S 6S", "10S AS", 1, "10S"),
        ("ducks under the winner with the highest it can", "4S 9S", "3S 8S KS", 0, "8S"),
        ("throws away a danger when it can't follow", "9S 4S", "2D AD", 0, "AD"),
        ("won't trump when it wants no more tricks", "9S 4S", "2H 3D", 0, "3D"),
        ("trumps when it needs a trick", "9S 4S 5S", "2H KD", 1, "2H")
    ])
    func choices(why: String, trick: String, hand: String, needed: Int, expected: String) {
        let view = OhHellTurnView(hand: cards(hand), upcard: cards("QH")[0], trick: Trick(leader: 0, cards: cards(trick)),
                                  played: [], needed: needed, isLeader: false)
        #expect(OhHellComputerPlayer.chooseCard(view) == cards(expected)[0], "\(why)")
    }

    /// Three careless players bid and play at random. The computer should make far more of its bids.
    @Test func beatsCarelessPlayers() throws {
        var generator = SeededGenerator(seed: 42)
        var computer = 0, others = 0
        for _ in 0..<20 {
            var game = OhHellGame(using: &generator)
            while game.phase != .gameOver {
                if game.phase == .handOver {
                    game.startNextHand(using: &generator)
                } else if game.turn == nil || game.turn == 0 {
                    try step(&game)
                } else if game.phase == .bidding {
                    try game.bid(Int.random(in: 0...max(1, game.handNumber / 2), using: &generator))
                } else {
                    try game.play(#require(game.legalCards.randomElement(using: &generator)))
                }
            }
            computer += game.scores[0]
            others += game.scores.dropFirst().reduce(0, +)
        }
        #expect(Double(computer) > Double(others) / 3 * 1.5)
    }

    @Test func aGameInProgressIsSavedAndOpensAgain() async throws {
        let storage = FakeStorage()
        let first = OhHellModel(storage: storage, pause: { _ in })
        await first.session.start()
        await first.session.settle()
        first.bid(1)
        await first.session.settle()
        #expect(first.game?.bids[OhHellModel.person] == 1)
        let reopened = OhHellModel(storage: storage, pause: { _ in })
        await reopened.session.start()
        #expect(reopened.game == first.game)
        #expect(reopened.session.notice == nil)
    }

    @Test func savedGamesThatDoNotAddUpAreRejected() throws {
        #expect(try game(["AS", "KS", "QS", "JS"], up: "2H").isConsistent)
        #expect(try !game(["AS", "AS", "QS", "JS"], up: "2H").isConsistent, "The same card twice")
        #expect(try !game(["AS", "KS", "QS", "JS"], up: "AS").isConsistent, "The turned-up card is in a hand")
        #expect(try !game(["AS", "KS", "QS", "JS"]).isConsistent, "No turned-up card before the last hand")
    }
}
