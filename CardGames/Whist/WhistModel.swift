// Connects the Whist rules and computer players to the Whist screen.
import Foundation

@MainActor
final class WhistModel {
    static let person = 0

    let session: GameSession<WhistGame>

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<WhistGame>.Pause? = nil) {
        session = GameSession(saveName: "whist", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return WhistGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            let wait = Duration.milliseconds(game.phase == .trickComplete ? 1400 : 600)
            return Self.move(for: game).map { AutomaticStep(wait: wait, move: $0) }
        }
    }

    var game: WhistGame? { session.game }

    var isYourTurn: Bool { game?.turn == Self.person }

    var playableCards: Set<Card> {
        guard let game, isYourTurn else { return [] }
        return Set(game.legalCards)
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
    static func move(for game: WhistGame) -> ((inout WhistGame) throws -> Void)? {
        switch game.phase {
        case .playing:
            return game.turnView.flatMap(TrumpComputerPlayer.chooseCard).map { card in { try $0.play(card) } }
        case .trickComplete:
            return { $0.collectTrick() }
        case .handOver, .gameOver:
            return nil
        }
    }
}
