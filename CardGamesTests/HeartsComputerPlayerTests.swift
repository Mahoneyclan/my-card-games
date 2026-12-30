// Checks the computer makes sensible choices in Hearts, and beats careless play.
import Testing
@testable import CardGames

struct HeartsComputerPlayerTests {
    @Test(arguments: [
        ("ducks under the winning card", "10C", "2C 9C KC", "9C"),
        ("drops the queen under a king", "KS", "2S QS AS", "QS"),
        ("dumps the queen when it can't follow", "5D", "AH QS KC", "QS"),
        ("dumps a risky spade before a heart", "5D", "AH KS KC", "KS"),
        ("sheds a high card on a harmless last play", "4C 9C 6C", "2C AC", "AC"),
        ("won't win the last play with the queen", "4S 9S 6S", "JS QS", "JS"),
        ("leads low, not high", "", "2C AC KD", "2C")
    ])
    func choices(why: String, trick: String, hand: String, expected: String) {
        let view = HeartsTurnView(variant: .blackLady, hand: cards(hand),
                                  trick: Trick(leader: 0, cards: cards(trick)), collected: [])
        #expect(HeartsComputerPlayer.chooseCard(view) == cards(expected)[0], "\(why)")
    }

    /// Seat 0 is winning the trick and seat 2 chooses. It should only step in when seat 0 is taking everything.
    @Test(arguments: [
        ("9H 3H", "2H KH", [8, 0, 0, 0], "KH"),
        ("9H 3H", "2H KH", [4, 4, 0, 0], "2H"),
        ("KC 2C", "AH 5D", [8, 0, 0, 0], "5D"),
        ("KC 2C", "AH 5D", [4, 4, 0, 0], "AH")
    ])
    func stopsAPlayerTakingEverything(trick: String, hand: String, taken: [Int], expected: String) {
        let view = HeartsTurnView(variant: .basic, hand: cards(hand), trick: Trick(leader: 0, cards: cards(trick)),
                                  collected: [], handPenalties: taken)
        #expect(HeartsComputerPlayer.chooseCard(view) == cards(expected)[0])
    }

    /// Three careless players pick any legal card. The computer should take far less than a fair quarter.
    @Test(arguments: HeartsVariant.allCases)
    func beatsCarelessPlayers(variant: HeartsVariant) throws {
        var generator = SeededGenerator(seed: 42)
        var computer = 0, everyone = 0
        for _ in 0..<200 {
            var game = HeartsGame(variant: variant, using: &generator)
            while game.phase == .playing || game.phase == .trickComplete {
                if game.phase == .trickComplete {
                    game.collectTrick()
                } else if game.turn == 0, let view = game.turnView {
                    try game.play(#require(HeartsComputerPlayer.chooseCard(view)))
                } else {
                    try game.play(#require(game.legalCards.randomElement(using: &generator)))
                }
            }
            computer += game.scores[0]
            everyone += game.scores.reduce(0, +)
        }
        #expect(Double(computer) / Double(everyone) < 0.15)
    }
}
