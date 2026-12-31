// Connects the Cribbage rules and computer player to the Cribbage screen.
import Foundation
import Observation

@MainActor @Observable
final class CribbageModel {
    static let person = 0

    @ObservationIgnored let session: GameSession<CribbageGame>

    /// Cards lifted for the crib, forgotten when a new hand is dealt.
    private struct Selection {
        var hand = ""
        var cards: Set<Card> = []
    }

    private var storedSelection = Selection()

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<CribbageGame>.Pause? = nil) {
        session = GameSession(saveName: "cribbage", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return CribbageGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: .milliseconds(game.phase == .roundOver ? 1800 : 1000), move: $0) }
        }
    }

    var game: CribbageGame? { session.game }
    var isYourTurn: Bool { game?.turn == Self.person }

    private var handName: String { "\(session.newGames) \(game?.handNumber ?? 0)" }
    var lifted: Set<Card> { storedSelection.hand == handName ? storedSelection.cards : [] }
    var canDiscard: Bool { lifted.count == CribbageGame.dealtCount - CribbageGame.keptCount }

    /// Cards that do something when tapped.
    var playableCards: Set<Card> {
        guard let game, isYourTurn else { return [] }
        return Set(game.phase == .discarding ? game.hands[Self.person] : game.legalCards)
    }

    /// Lifts a card for the crib, or plays it.
    func tap(_ card: Card) {
        guard let game, playableCards.contains(card) else { return }
        if game.phase == .discarding {
            storedSelection = Selection(hand: handName, cards: lifted.symmetricDifference([card]))
        } else {
            session.perform { try $0.play(card) }
        }
    }

    func discard() {
        guard isYourTurn, canDiscard else { return }
        let cards = Array(lifted)
        session.perform { try $0.discard(cards) }
    }

    func nextHand() {
        session.perform { game in
            var generator = SystemRandomNumberGenerator()
            game.startNextHand(using: &generator)
        }
    }

    /// What happens next by itself, with the computer choosing for whoever's turn it is.
    static func move(for game: CribbageGame) -> ((inout CribbageGame) throws -> Void)? {
        switch game.phase {
        case .discarding:
            return game.turnView.map(CribbageComputerPlayer.chooseDiscards).map { cards in { try $0.discard(cards) } }
        case .playing:
            return game.turnView.flatMap(CribbageComputerPlayer.chooseCard).map { card in { try $0.play(card) } }
        case .roundOver:
            return { $0.startNextRound() }
        case .handOver, .gameOver:
            return nil
        }
    }
}
