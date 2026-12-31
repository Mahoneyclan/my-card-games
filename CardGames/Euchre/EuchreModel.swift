// Connects the Euchre rules and computer players to the Euchre screen.
import Foundation
import Observation

@MainActor @Observable
final class EuchreModel {
    static let person = 0

    @ObservationIgnored let session: GameSession<EuchreGame>

    /// Choices made on screen but not played yet.
    private struct Selection {
        var newGames = 0
        var card: Card?
        var isAlone = false
    }

    private var storedSelection = Selection()

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<EuchreGame>.Pause? = nil) {
        session = GameSession(saveName: "euchre", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return EuchreGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: Self.wait(game.phase), move: $0) }
        }
    }

    var game: EuchreGame? { session.game }

    private static func wait(_ phase: EuchreGame.Phase) -> Duration {
        switch phase {
        case .accepting, .naming: .milliseconds(900)
        case .dealerDiscard: .milliseconds(1500) // Time to see who chose trumps.
        case .allPassed: .milliseconds(2000)
        case .trickComplete: .milliseconds(1400)
        case .playing, .handOver, .gameOver: .milliseconds(600)
        }
    }

    // MARK: The person's moves

    private var selection: Selection {
        get { storedSelection.newGames == session.newGames ? storedSelection : Selection(newGames: session.newGames) }
        set { storedSelection = newValue }
    }

    var isYourTurn: Bool { game?.turn == Self.person }
    /// The card lifted to throw away as dealer.
    var lifted: Card? { selection.card }
    var isAlone: Bool {
        get { selection.isAlone }
        set { selection.isAlone = newValue }
    }

    var playableCards: Set<Card> {
        guard let game, isYourTurn else { return [] }
        return Set(game.phase == .dealerDiscard ? game.hands[Self.person] : game.legalCards)
    }

    func pass() {
        guard isYourTurn else { return }
        clearSelection()
        session.perform { try $0.pass() }
    }

    func choose(_ suit: Suit) {
        guard isYourTurn else { return }
        let alone = isAlone
        clearSelection()
        session.perform { try $0.choose(suit, alone: alone) }
    }

    /// Lifts a card to throw away as dealer, or plays it, depending on the stage.
    func tap(_ card: Card) {
        guard let game, playableCards.contains(card) else { return }
        if game.phase == .dealerDiscard {
            selection.card = selection.card == card ? nil : card
        } else {
            session.perform { try $0.play(card) }
        }
    }

    func discard() {
        guard isYourTurn, let card = lifted else { return }
        clearSelection()
        session.perform { try $0.discard(card) }
    }

    func nextHand() {
        clearSelection()
        session.perform { Self.deal(&$0) }
    }

    private func clearSelection() { selection = Selection(newGames: session.newGames) }

    private static func deal(_ game: inout EuchreGame) {
        var generator = SystemRandomNumberGenerator()
        game.startNextHand(using: &generator)
    }

    // MARK: The computer players

    /// What happens next by itself, with the computer choosing for whoever's turn it is.
    static func move(for game: EuchreGame) -> ((inout EuchreGame) throws -> Void)? {
        switch game.phase {
        case .accepting, .naming:
            guard let view = game.callingView else { return nil }
            guard let choice = EuchreComputerCaller.choose(view) else { return { try $0.pass() } }
            return { try $0.choose(choice.suit, alone: choice.alone) }
        case .allPassed:
            return { deal(&$0) }
        case .dealerDiscard:
            guard let trumps = game.trumps else { return nil }
            return EuchreComputerCaller.chooseDiscard(game.hands[game.dealer], trumps).map { card in { try $0.discard(card) } }
        case .playing:
            return game.turnView.flatMap(TrumpComputerPlayer.chooseCard).map { card in { try $0.play(card) } }
        case .trickComplete:
            return { $0.collectTrick() }
        case .handOver, .gameOver:
            return nil
        }
    }
}
