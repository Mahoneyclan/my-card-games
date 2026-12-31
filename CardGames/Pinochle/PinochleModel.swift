// Connects the Pinochle rules and computer player to the Pinochle screen.
import Foundation

@MainActor
final class PinochleModel {
    static let person = 0

    let session: GameSession<PinochleGame>

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<PinochleGame>.Pause? = nil) {
        session = GameSession(saveName: "pinochle", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return PinochleGame(using: &generator)
        } nextStep: { game in
            // With nothing to claim there's no choice to make, so your draw happens by itself.
            let isYourChoice = game.phase != .melding || !game.availableMelds.isEmpty || game.nineToShow != nil
            guard game.turn != Self.person || !isYourChoice else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: Self.wait(game), move: $0) }
        }
    }

    var game: PinochleGame? { session.game }

    private static func wait(_ game: PinochleGame) -> Duration {
        switch game.phase {
        case .trickComplete: .milliseconds(1400)
        case .melding: .milliseconds(game.hasMelded ? 1600 : 500) // Long enough to see what Ann claimed.
        case .playing, .handOver, .gameOver: .milliseconds(700)
        }
    }

    var isYourTurn: Bool { game?.turn == Self.person }

    var playableCards: Set<Card> {
        guard let game, isYourTurn else { return [] }
        return Set(game.legalCards)
    }

    func play(_ card: Card) {
        guard playableCards.contains(card) else { return }
        session.perform { try $0.play(card) }
    }

    func claim(_ meld: PinochleMeld) {
        guard isYourTurn else { return }
        session.perform { try $0.claim(meld) }
    }

    func showNine() {
        guard isYourTurn else { return }
        session.perform { try $0.showNine() }
    }

    func draw() {
        guard isYourTurn else { return }
        session.perform { $0.draw() }
    }

    func nextHand() {
        session.perform { game in
            var generator = SystemRandomNumberGenerator()
            game.startNextHand(using: &generator)
        }
    }

    /// What happens next by itself, with the computer choosing for whoever's turn it is.
    static func move(for game: PinochleGame) -> ((inout PinochleGame) throws -> Void)? {
        switch game.phase {
        case .playing:
            return game.turnView.flatMap(PinochleComputerPlayer.chooseCard).map { card in { try $0.play(card) } }
        case .trickComplete:
            return { $0.collectTrick() }
        case .melding:
            if game.nineToShow != nil { return { try $0.showNine() } }
            if let best = game.availableMelds.first { return { try $0.claim(best) } }
            return { $0.draw() }
        case .handOver, .gameOver:
            return nil
        }
    }
}
