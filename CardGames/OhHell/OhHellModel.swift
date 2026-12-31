// Connects the Oh Hell rules and computer players to the Oh Hell screen.
import Foundation

@MainActor
final class OhHellModel {
    static let person = 0

    let session: GameSession<OhHellGame>

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<OhHellGame>.Pause? = nil) {
        session = GameSession(saveName: "oh-hell", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return OhHellGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: Self.wait(game.phase), move: $0) }
        }
    }

    var game: OhHellGame? { session.game }

    private static func wait(_ phase: OhHellGame.Phase) -> Duration {
        switch phase {
        case .bidding: .milliseconds(900)
        case .trickComplete: .milliseconds(1400)
        case .playing, .handOver, .gameOver: .milliseconds(600)
        }
    }

    var isYourTurn: Bool { game?.turn == Self.person }

    var playableCards: Set<Card> {
        guard let game, isYourTurn else { return [] }
        return Set(game.legalCards)
    }

    func bid(_ tricks: Int) {
        guard let game, isYourTurn, game.phase == .bidding else { return }
        session.perform { try $0.bid(tricks) }
    }

    func play(_ card: Card) {
        guard playableCards.contains(card) else { return }
        session.perform { try $0.play(card) }
    }

    func nextHand() {
        session.perform { game in
            var generator = SystemRandomNumberGenerator()
            game.startNextHand(using: &generator)
        }
    }

    /// What happens next by itself, with the computer choosing for whoever's turn it is.
    static func move(for game: OhHellGame) -> ((inout OhHellGame) throws -> Void)? {
        switch game.phase {
        case .bidding:
            return game.turnView.map(OhHellComputerPlayer.chooseBid).map { bid in { try $0.bid(bid) } }
        case .playing:
            return game.turnView.flatMap(OhHellComputerPlayer.chooseCard).map { card in { try $0.play(card) } }
        case .trickComplete:
            return { $0.collectTrick() }
        case .handOver, .gameOver:
            return nil
        }
    }
}
