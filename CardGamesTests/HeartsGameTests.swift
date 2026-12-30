// Checks the Hearts rules against the rulebook, pages 88–89.
import Testing
@testable import CardGames

struct HeartsGameTests {
    @Test func dealsEveryCardAndLeftOfDealerLeads() {
        var generator = SeededGenerator(seed: 1)
        let game = HeartsGame(variant: .basic, using: &generator)
        #expect(game.hands.map(\.count) == [13, 13, 13, 13])
        #expect(Set(game.hands.flatMap { $0 }) == Set(Card.deck))
        #expect(game.turn == (game.dealer + 1) % 4)
        #expect(game.isConsistent)
    }

    @Test func mustFollowSuitIfAble() throws {
        var game = HeartsGame(variant: .basic, hands: [cards("5C"), cards("9C 2D"), cards("3D 4H"), cards("KC")], dealer: 3)
        try game.play(cards("5C")[0])
        #expect(game.legalCards == cards("9C"))
        #expect(throws: HeartsGame.PlayError.self) { try game.play(cards("2D")[0]) }
        try game.play(cards("9C")[0])
        #expect(Set(game.legalCards) == Set(cards("3D 4H")), "With no clubs, anything goes, hearts included")
    }

    @Test func highestCardOfLedSuitWinsScoresAndLeadsNext() throws {
        var game = HeartsGame(variant: .blackLady, hands: [cards("5C 2C"), cards("9C 3C"), cards("AH 4D"), cards("QS 6D")], dealer: 3)
        for card in cards("5C 9C AH QS") { try game.play(card) }
        #expect(game.phase == .trickComplete)
        #expect(game.turn == nil)
        game.collectTrick()
        #expect(game.handPenalties == [0, 14, 0, 0])
        #expect(game.turn == 1)
    }

    @Test(arguments: [(HeartsVariant.basic, 1, 0, 13), (.blackLady, 1, 13, 26)])
    func penalties(variant: HeartsVariant, heart: Int, lady: Int, wholeHand: Int) {
        #expect(variant.penalty(for: cards("KH")[0]) == heart)
        #expect(variant.penalty(for: cards("QS")[0]) == lady)
        #expect(variant.penalty(for: cards("KS")[0]) == 0)
        #expect(Card.deck.reduce(0) { $0 + variant.penalty(for: $1) } == wholeHand)
    }

    /// Seat 0 takes every heart in 13 tricks' worth of cards; the queen of spades is held back.
    @Test(arguments: [(HeartsVariant.basic, HeartsGame.Phase.handOver), (.blackLady, .playing)])
    func handEndsOnlyWhenAllPenaltyCardsAreOut(variant: HeartsVariant, expected: HeartsGame.Phase) throws {
        var game = HeartsGame(variant: variant, hands: [
            cards("AH KH QH JH 2S"), cards("10H 9H 8H 3S QS"), cards("7H 6H 5H 4S 5S"), cards("4H 3H 2H 6S 7S")
        ], dealer: 3)
        for trick in ["AH 10H 7H 4H", "KH 9H 6H 3H", "QH 8H 5H 2H", "JH 3S 4S 6S"] {
            for card in cards(trick) { try game.play(card) }
            game.collectTrick()
        }
        #expect(game.phase == expected)
        #expect(game.handPenalties == [13, 0, 0, 0])
        #expect(game.scores == (expected == .handOver ? [0, 13, 13, 13] : [0, 0, 0, 0]))
    }

    @Test(arguments: [
        ([37, 9, 9, 20], HeartsGame.Phase.handOver, []),
        ([38, 9, 12, 20], .gameOver, [1]),
        ([40, 9, 10, 20], .gameOver, [1, 2])
    ])
    func gameEndsAtFiftyAndLowestWins(before: [Int], phase: HeartsGame.Phase, winners: [Int]) throws {
        var game = HeartsGame(variant: .basic, hands: [
            cards("AH KH QH 2S"), cards("10H 9H 8H 3S"), cards("7H 6H 5H JH"), cards("4H 3H 2H 2C")
        ], dealer: 3, scores: before)
        // Seat 0 takes 12 points and seat 1 takes one.
        for trick in ["AH 10H 7H 4H", "KH 9H 6H 3H", "QH 8H 5H 2H", "2S 3S JH 2C"] {
            for card in cards(trick) { try game.play(card) }
            game.collectTrick()
        }
        #expect(game.phase == phase)
        #expect(game.winners == winners)
    }

    /// Owner's rule: taking every penalty card scores nothing and gives everyone else the lot.
    /// In Black Lady the queen of spades is needed too.
    @Test(arguments: [
        ("AS", 0, [0, 26, 26, 26]),
        ("2S", nil, [13, 13, 0, 0])
    ] as [(String, Int?, [Int])])
    func blackLadySweepNeedsTheQueenToo(lastLead: String, sweeper: Int?, scores: [Int]) throws {
        var game = HeartsGame(variant: .blackLady, hands: [
            cards("AH KH QH JH " + lastLead), cards("10H 9H 8H 3S QS"), cards("7H 6H 5H 4S 5S"), cards("4H 3H 2H 6S 7S")
        ], dealer: 3)
        for trick in ["AH 10H 7H 4H", "KH 9H 6H 3H", "QH 8H 5H 2H", "JH 3S 4S 6S", lastLead + " QS 5S 7S"] {
            for card in cards(trick) { try game.play(card) }
            game.collectTrick()
        }
        #expect(game.phase == .handOver)
        #expect(game.sweeper == sweeper)
        #expect(game.scores == scores)
    }

    /// Plays whole games, checking every card and point is accounted for along the way.
    @Test(arguments: HeartsVariant.allCases, [UInt64(1), 2, 3, 4, 5])
    func wholeGamesAddUp(variant: HeartsVariant, seed: UInt64) throws {
        var generator = SeededGenerator(seed: seed)
        var game = HeartsGame(variant: variant, using: &generator)
        let pointsPerHand = variant == .basic ? 13 : 26
        var expectedScores = [0, 0, 0, 0]
        while game.phase != .gameOver {
            #expect(game.isConsistent)
            switch game.phase {
            case .playing:
                let view = try #require(game.turnView)
                try game.play(#require(HeartsComputerPlayer.chooseCard(view)))
            case .trickComplete:
                game.collectTrick()
                if game.phase != .playing {
                    #expect(game.handPenalties.reduce(0, +) == pointsPerHand)
                    expectedScores = zip(expectedScores, game.handScores).map(+)
                    #expect(game.scores == expectedScores)
                }
            case .handOver, .gameOver:
                let dealer = game.dealer
                game.startNextHand(using: &generator)
                #expect(game.dealer == (dealer + 1) % 4)
            }
        }
        #expect(game.scores.contains { $0 >= HeartsGame.targetScore })
    }
}
