// Connects the Hearts rules and computer players to the Hearts screen.
import Foundation

@MainActor
final class HeartsModel {
    static let person = 0

    let session: GameSession<HeartsGame>

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<HeartsGame>.Pause? = nil) {
        // The version is part of the saved game, so the last one played is the one that opens.
        session = GameSession(saveName: "hearts", storage: storage, records: records, pause: pause) {
            Self.deal(.basic)
        } nextStep: { game in
            if game.phase == .trickComplete {
                return AutomaticStep(wait: .milliseconds(1400)) { $0.collectTrick() }
            }
            guard game.turn != Self.person, let view = game.turnView,
                  let card = HeartsComputerPlayer.chooseCard(view) else { return nil }
            return AutomaticStep(wait: .milliseconds(600)) { try $0.play(card) }
        }
    }

    var game: HeartsGame? { session.game }

    var playableCards: Set<Card> {
        guard let game, game.turn == Self.person else { return [] }
        return Set(game.legalCards)
    }

    func play(_ card: Card) {
        guard playableCards.contains(card) else { return }
        session.perform { try $0.play(card) }
    }

    func newGame(_ variant: HeartsVariant) { session.begin(Self.deal(variant)) }

    private static func deal(_ variant: HeartsVariant) -> HeartsGame {
        var generator = SystemRandomNumberGenerator()
        return HeartsGame(variant: variant, using: &generator)
    }

    func nextHand() {
        session.perform { game in
            var generator = SystemRandomNumberGenerator()
            game.startNextHand(using: &generator)
        }
    }
}
