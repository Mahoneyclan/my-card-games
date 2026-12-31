// Connects the Canasta rules and computer players to the Canasta screen.
import Foundation
import Observation

@MainActor @Observable
final class CanastaModel {
    static let person = 0

    @ObservationIgnored let session: GameSession<CanastaGame>

    /// The cards lifted out of the hand, and why the last choice didn't work.
    private struct Selection {
        var newGames = 0
        var cards: Set<Card> = []
        var hint: String?
    }

    private var storedSelection = Selection()

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<CanastaGame>.Pause? = nil) {
        session = GameSession(saveName: "canasta", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return CanastaGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: .milliseconds(1000), move: $0) }
        }
    }

    var game: CanastaGame? { session.game }

    /// The game, only when it's the person's turn to do something.
    var turnGame: CanastaGame? {
        guard let game, game.turn == Self.person, game.phase == .draw || game.phase == .meld else { return nil }
        return game
    }

    // MARK: Choosing cards

    private var selection: Selection {
        get { storedSelection.newGames == session.newGames ? storedSelection : Selection(newGames: session.newGames) }
        set { storedSelection = newValue }
    }

    var lifted: Set<Card> { selection.cards }
    var hint: String? { selection.hint }

    /// Lifts a card out of the hand, or puts it back. Allowed while others play, for planning ahead.
    func lift(_ card: Card) {
        guard game?.hands[Self.person].contains(card) == true else { return }
        selection.hint = nil
        selection.cards.formSymmetricDifference([card])
    }

    // MARK: Moves

    var canDraw: Bool { turnGame.map { $0.phase == .draw && !$0.stock.isEmpty } ?? false }
    var canTakePile: Bool { turnGame.map { !$0.waysToTakePile.isEmpty } ?? false }
    /// The stock is empty, so the choice is to take the pile or finish.
    var canEndHand: Bool { turnGame.map { $0.phase == .draw && $0.stock.isEmpty } ?? false }
    var canGoOut: Bool { turnGame.map { $0.phase == .meld && $0.hands[Self.person].isEmpty } ?? false }
    var canDiscard: Bool { turnGame?.phase == .meld && lifted.count == 1 }

    func draw() { attempt { try $0.drawFromStock() } }
    func endHand() { attempt { try $0.endHand() } }
    func goOut() { attempt { try $0.goOut() } }

    /// Uses the lifted cards with the top discard. With none lifted, the top card joins a set if it can.
    func takePile() {
        let cards = Array(lifted)
        attempt { try $0.takePile(using: cards) }
    }

    func makeSet() {
        let cards = Array(lifted)
        attempt { try $0.lay(cards) }
    }

    /// With cards lifted, adds them to the set. Otherwise takes back what was laid on it this turn.
    func tapSet(_ rank: Rank) {
        let cards = Array(lifted)
        if cards.isEmpty { attempt { $0.takeBack(rank) } } else { attempt { try $0.lay(cards, onto: rank) } }
    }

    func discard() {
        guard canDiscard, let card = lifted.first else { return }
        attempt { try $0.discard(card) }
    }

    func nextHand() {
        selection = Selection(newGames: session.newGames)
        session.perform { game in
            var generator = SystemRandomNumberGenerator()
            game.startNextHand(using: &generator)
        }
    }

    /// Tries a move. If the rules don't allow it, says why and leaves the cards lifted.
    private func attempt(_ move: (inout CanastaGame) throws -> Void) {
        guard var trial = turnGame else { return }
        do {
            try move(&trial)
        } catch CanastaGame.MoveError.notAllowed(let why) {
            selection.hint = why
            return
        } catch {
            selection.hint = "That move couldn't be made"
            return
        }
        selection = Selection(newGames: session.newGames)
        session.perform(move)
    }

    // MARK: The computer players

    /// The computer's choice for whoever's turn it is.
    static func move(for game: CanastaGame) -> ((inout CanastaGame) throws -> Void)? {
        let view = game.turnView
        switch game.phase {
        case .draw:
            if let plan = CanastaComputerPlayer.pilePlan(view, ways: game.waysToTakePile) {
                let take: (inout CanastaGame) throws -> Void = { game in
                    for lay in plan.first { try game.lay(lay.cards, onto: lay.rank) }
                    try game.takePile(using: plan.using)
                }
                var trial = game
                // Some plans would leave too few cards. Drawing is always allowed instead.
                if (try? take(&trial)) != nil { return take }
            }
            return game.stock.isEmpty ? { try $0.endHand() } : { try $0.drawFromStock() }
        case .meld:
            if view.hand.isEmpty { return { try $0.goOut() } }
            let lays = CanastaComputerPlayer.lays(view)
            if !lays.isEmpty { return { game in for lay in lays { try game.lay(lay.cards, onto: lay.rank) } } }
            return CanastaComputerPlayer.chooseDiscard(view).map { card in { try $0.discard(card) } }
        case .handOver, .gameOver:
            return nil
        }
    }
}
