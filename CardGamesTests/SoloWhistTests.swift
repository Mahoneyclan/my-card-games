// Checks Solo Whist against the rulebook, pages 154–156, and that the computer bids and plays sensibly.
import Testing
@testable import CardGames

@MainActor
struct SoloWhistTests {
    /// One whole suit each: seat 0 has spades, 1 hearts, 2 diamonds and 3 clubs. Seat 3 deals and turns up a club,
    /// so seat 0 bids and leads first, and Cam (seat 3) has every trump.
    private func game(scores: [Int] = [0, 0, 0, 0], handNumber: Int = 1) -> SoloWhistGame {
        let hands = [Suit.spades, .hearts, .diamonds, .clubs].map { suit in Card.deck.filter { $0.suit == suit } }
        return SoloWhistGame(hands: hands, upcard: cards("2C")[0], dealer: 3, scores: scores, handNumber: handNumber)
    }

    private func step(_ game: inout SoloWhistGame) throws {
        let move = try #require(SoloWhistModel.move(for: game))
        try move(&game)
    }

    // MARK: Bidding

    /// Calls in order from seat 0: "p" passes, "a" accepts, anything else is a bid.
    private func auction(_ calls: String) throws -> SoloAuction {
        var auction = SoloAuction(opener: 0)
        for call in calls.split(separator: " ") {
            let seat = try #require(auction.turn)
            switch call {
            case "p": try auction.add(.init(seat: seat))
            case "a": try auction.add(.init(seat: seat, isAcceptance: true))
            default:
                let bid: SoloBid = try #require(SoloBid(rawValue: String(call)))
                try auction.add(.init(seat: seat, bid: bid))
            }
        }
        return auction
    }

    @Test(arguments: [
        ("everyone passes", "p p p p", nil, 0, nil),
        ("a lone bid", "p solo p p", .solo, 1, nil),
        ("a later player accepts a proposal", "proposal p a p", .proposal, 0, 2),
        ("the opener can accept after passing", "p proposal p p a", .proposal, 1, 0),
        ("nobody accepts, and the proposer passes", "p proposal p p p p", nil, 0, nil),
        ("nobody accepts, and the proposer goes higher", "proposal p p p solo", .solo, 0, nil),
        ("an outbid player can go higher", "solo misere p p abondance p", .abondance, 0, nil),
        ("an outbid partner can go higher", "proposal a solo p p misere p", .misere, 1, nil),
        ("nothing beats the top bid", "abondance-declaree", .abondanceDeclaree, 0, nil)
    ] as [(String, String, SoloBid?, Int, Int?)])
    func bidding(why: String, calls: String, bid: SoloBid?, bidder: Int, partner: Int?) throws {
        let auction = try auction(calls)
        #expect(auction.turn == nil, "\(why): the bidding should be over")
        #expect(auction.contract == bid.map { .init(bid: $0, bidder: bidder, partner: partner) }, "\(why)")
        #expect(auction.isConsistent)
    }

    @Test func refusesCallsThatAreNotAllowed() throws {
        #expect(throws: (any Error).self, "Must beat the last bid") { try self.auction("solo proposal") }
        #expect(throws: (any Error).self, "Nothing to accept") { try self.auction("solo a") }
        #expect(throws: (any Error).self, "Only one partner") { try self.auction("proposal a a") }
        #expect(throws: (any Error).self, "The opener passed, so can only accept") { try self.auction("p proposal p p solo") }
    }

    // MARK: Scoring

    /// Plays one contract out. Whoever has trumps, or leads in no trumps, wins every trick.
    @Test(arguments: [
        ("a partnership wins all 13, five over", .proposal, 0, 3, [10, -10, -10, 10]),
        ("a partnership wins none, eight short", .proposal, 0, 1, [-13, -13, 13, 13]),
        ("solo with eight over", .solo, 3, nil, [-18, -18, -18, 54]),
        ("solo five short", .solo, 0, nil, [-45, 15, 15, 15]),
        ("a misère that wins the first trick", .misere, 0, nil, [-45, 15, 15, 15]),
        ("a misère that wins none", .misere, 1, nil, [-15, 45, -15, -15]),
        ("abondance with four over, in the bidder's own suit", .abondance, 0, nil, [72, -24, -24, -24]),
        ("royal abondance nine short, in the turned-up suit", .royalAbondance, 0, nil, [-87, 29, 29, 29]),
        ("misère ouverte", .misereOuverte, 2, nil, [-30, -30, 90, -30]),
        ("abondance déclarée, where the bidder leads", .abondanceDeclaree, 2, nil, [-40, -40, 120, -40])
    ] as [(String, SoloBid, Int, Int?, [Int])])
    func scoring(why: String, bid: SoloBid, bidder: Int, partner: Int?, expected: [Int]) throws {
        var game = game()
        while game.phase == .bidding {
            let hasBid = game.auction.calls.contains { $0.bid != nil }
            if game.turn == bidder, !hasBid { try game.call(bid) } else if game.turn == partner, hasBid { try game.accept() } else { try game.call(nil) }
        }
        while game.result == nil { try step(&game) }
        #expect(game.result?.points == expected, "\(why)")
        #expect(game.scores == expected)
        #expect(game.isConsistent)
        if bid == .misere, bidder == 0 { #expect(game.played.count == 4, "It stops at the first trick won") }
    }

    @Test func theGameEndsAfterEightHandsAndTheHighestScoreWins() throws {
        var game = game(scores: [50, -10, -20, -20], handNumber: 8)
        for bid in [SoloBid.solo, nil, nil, nil] { try game.call(bid) }
        while game.result == nil { try step(&game) }
        #expect(game.phase == .gameOver)
        #expect(game.scores == [5, 5, -5, -5])
        #expect(game.winners == [0, 1])
        #expect(game.outcome == .tied)
    }

    @Test func aThrownInHandDoesNotCount() throws {
        var generator = SeededGenerator(seed: 3)
        var game = game(scores: [3, -3, 0, 0], handNumber: 4)
        for _ in 0..<4 { try game.call(nil) }
        #expect(game.phase == .allPassed)
        game.startNextHand(using: &generator)
        #expect(game.phase == .bidding && game.handNumber == 4 && game.dealer == 0 && game.scores == [3, -3, 0, 0])
    }

    // MARK: Playing

    @Test func theBidderCardsAreFaceUpOnlyAfterTheFirstTrick() throws {
        var game = game()
        for bid in [nil, SoloBid.misereOuverte, nil, nil] { try game.call(bid) }
        while game.phase != .trickComplete {
            #expect(game.faceUpSeat == nil)
            #expect(game.turnView?.faceUp == nil)
            try step(&game)
        }
        game.collectTrick()
        #expect(game.faceUpSeat == 1)
        #expect(game.turnView?.faceUp == game.hands[1])
    }

    @Test func wholeGamesAddUp() throws {
        var generator = SeededGenerator(seed: 1)
        var bids: Set<SoloBid> = []
        for _ in 0..<12 {
            var game = SoloWhistGame(using: &generator)
            while game.phase != .gameOver {
                #expect(game.isConsistent)
                if game.phase == .handOver { game.startNextHand(using: &generator) } else { try step(&game) }
                if let bid = game.contract?.bid { bids.insert(bid) }
            }
            #expect(game.isConsistent)
            #expect(game.scores.reduce(0, +) == 0)
        }
        #expect(bids.isSuperset(of: [.proposal, .solo]))
    }

    /// The computer should make most of the bids it chooses, and gain points from them.
    @Test func bidsSensibly() throws {
        var generator = SeededGenerator(seed: 42)
        var made = 0, played = 0, gained = 0
        for _ in 0..<250 {
            var game = SoloWhistGame(using: &generator)
            while game.result == nil, game.phase != .allPassed { try step(&game) }
            guard let result = game.result, let contract = game.contract else { continue }
            played += 1
            made += result.isMade ? 1 : 0
            gained += result.points[contract.bidder]
        }
        #expect(played > 180, "Not too many hands thrown in")
        #expect(Double(made) > Double(played) * 0.65)
        #expect(gained > played * 5)
    }

    // MARK: Saving

    @Test func whistAndSoloWhistKeepTheirOwnGamesAndTheLastPlayedOpensFirst() async throws {
        let storage = FakeStorage()
        let first = WhistVersions(storage: storage)
        await first.open()
        #expect(first.version == .whist)
        await first.whist.session.start()
        await first.solo.session.start()
        await first.whist.session.settle()
        await first.solo.session.settle()
        await first.choose(.solo)

        let reopened = WhistVersions(storage: storage)
        await reopened.open()
        #expect(reopened.version == .solo)
        await reopened.whist.session.start()
        await reopened.solo.session.start()
        #expect(reopened.whist.game == first.whist.game && reopened.solo.game == first.solo.game)
        #expect(reopened.whist.session.notice == nil && reopened.solo.session.notice == nil)
    }

    @Test func aGameInProgressIsSavedAndOpensAgain() async throws {
        let storage = FakeStorage()
        let first = SoloWhistModel(storage: storage, pause: { _ in })
        await first.session.start()
        await first.session.settle()
        first.call(nil)
        await first.session.settle()
        let reopened = SoloWhistModel(storage: storage, pause: { _ in })
        await reopened.session.start()
        #expect(reopened.game == first.game)
        #expect(reopened.session.notice == nil)
    }

    @Test func savedGamesThatDoNotAddUpAreRejected() {
        #expect(game().isConsistent)
        let deck = Card.deck
        #expect(!SoloWhistGame(hands: [deck, [], [], []], upcard: deck[0], dealer: 0).isConsistent, "Uneven hands")
        #expect(!game(scores: [5, 0, 0, 0]).isConsistent, "Every point won is a point lost")
        #expect(!game(handNumber: 9).isConsistent, "Past the end of the game")
    }
}
