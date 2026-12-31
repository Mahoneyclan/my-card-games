// Connects the Casino rules and computer player to the Casino screen.
import Foundation
import Observation

@MainActor @Observable
final class CasinoModel {
    static let person = 0

    @ObservationIgnored let session: GameSession<CasinoGame>

    /// Your card and what you've picked from the table, forgotten when the turn is over.
    private struct Selection {
        var turn = ""
        var card: Card?
        var loose: Set<Card> = []
        var builds: Set<Int> = []
    }

    private var storedSelection = Selection()

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<CasinoGame>.Pause? = nil) {
        session = GameSession(saveName: "casino", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return CasinoGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: .milliseconds(1500), move: $0) }
        }
    }

    var game: CasinoGame? { session.game }
    var isYourTurn: Bool { game?.turn == Self.person }

    // MARK: Choosing

    private var turnName: String {
        guard let game else { return "" }
        return "\(session.newGames) \(game.handNumber) \(game.stock.count) \(game.hands[Self.person].count)"
    }

    private var selection: Selection {
        get { storedSelection.turn == turnName ? storedSelection : Selection(turn: turnName) }
        set { storedSelection = newValue }
    }

    var lifted: Card? { selection.card }
    var pickedLoose: Set<Card> { selection.loose }
    var pickedBuilds: Set<Int> { selection.builds }

    /// Lifts a card and picks the best it can take, ready to change. Tapping it again puts it back.
    func lift(_ card: Card) {
        guard let game, isYourTurn, game.hands[Self.person].contains(card) else { return }
        guard lifted != card else { return selection = Selection(turn: turnName) }
        let most = CasinoRules.bestTake(by: card, loose: game.loose, builds: game.builds)
        selection = Selection(turn: turnName, card: card, loose: most?.loose ?? [], builds: most?.builds ?? [])
    }

    func pick(_ card: Card) {
        guard lifted != nil else { return }
        selection.loose.formSymmetricDifference([card])
    }

    func pick(build index: Int) {
        guard lifted != nil else { return }
        selection.builds.formSymmetricDifference([index])
    }

    /// What the lifted card can do with the picked cards.
    var moves: [CasinoMove] {
        guard let game, isYourTurn, let lifted else { return [] }
        return game.moves(for: lifted, loose: pickedLoose, builds: pickedBuilds)
    }

    // MARK: Moves

    func play(_ move: CasinoMove) {
        guard isYourTurn else { return }
        session.perform { try $0.play(move) }
    }

    func nextHand() {
        session.perform { game in
            var generator = SystemRandomNumberGenerator()
            game.startNextHand(using: &generator)
        }
    }

    /// What happens next by itself, with the computer choosing for whoever's turn it is.
    static func move(for game: CasinoGame) -> ((inout CasinoGame) throws -> Void)? {
        game.turnView.flatMap(CasinoComputerPlayer.chooseMove).map { move in { try $0.play(move) } }
    }
}
