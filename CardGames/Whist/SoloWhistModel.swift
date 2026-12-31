// Connects the Solo Whist rules and computer players to the Solo Whist screen.
import Foundation

@MainActor
final class SoloWhistModel {
    static let person = 0

    let session: GameSession<SoloWhistGame>

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<SoloWhistGame>.Pause? = nil) {
        session = GameSession(saveName: "solo-whist", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return SoloWhistGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: Self.wait(game.phase), move: $0) }
        }
    }

    var game: SoloWhistGame? { session.game }

    private static func wait(_ phase: SoloWhistGame.Phase) -> Duration {
        switch phase {
        case .bidding, .choosingTrumps: .milliseconds(900)
        case .allPassed: .milliseconds(2000)
        case .trickComplete: .milliseconds(1400)
        case .playing, .handOver, .gameOver: .milliseconds(600)
        }
    }

    var isYourTurn: Bool { game?.turn == Self.person }

    /// What you may bid now. Nil when it isn't your turn to bid.
    var options: SoloAuction.Options? {
        guard let game, isYourTurn, game.phase == .bidding else { return nil }
        return game.auction.options(for: Self.person)
    }

    var playableCards: Set<Card> {
        guard let game, isYourTurn else { return [] }
        return Set(game.legalCards)
    }

    /// Nil to pass.
    func call(_ bid: SoloBid?) {
        guard options != nil else { return }
        session.perform { try $0.call(bid) }
    }

    func accept() {
        guard options?.canAccept == true else { return }
        session.perform { try $0.accept() }
    }

    func nameTrumps(_ suit: Suit) {
        guard isYourTurn else { return }
        session.perform { try $0.nameTrumps(suit) }
    }

    func play(_ card: Card) {
        guard playableCards.contains(card) else { return }
        session.perform { try $0.play(card) }
    }

    func nextHand() { session.perform(Self.deal) }

    private static func deal(_ game: inout SoloWhistGame) {
        var generator = SystemRandomNumberGenerator()
        game.startNextHand(using: &generator)
    }

    /// What happens next by itself, with the computer choosing for whoever's turn it is.
    static func move(for game: SoloWhistGame) -> ((inout SoloWhistGame) throws -> Void)? {
        switch game.phase {
        case .bidding:
            guard let view = game.biddingView else { return nil }
            switch SoloWhistComputerBidder.choose(view) {
            case .pass: return { try $0.call(nil) }
            case .accept: return { try $0.accept() }
            case .bid(let bid): return { try $0.call(bid) }
            }
        case .allPassed:
            return deal
        case .choosingTrumps:
            guard let turn = game.turn else { return nil }
            let suit = SoloWhistComputerBidder.chooseTrumps(game.hands[turn])
            return { try $0.nameTrumps(suit) }
        case .playing:
            return game.turnView.flatMap(SoloWhistComputerPlayer.chooseCard).map { card in { try $0.play(card) } }
        case .trickComplete:
            return { $0.collectTrick() }
        case .handOver, .gameOver:
            return nil
        }
    }
}
