// Connects the Gin Rummy rules and computer player to the Gin Rummy screen.
import Foundation
import Observation

@MainActor @Observable
final class GinRummyModel {
    static let person = GinRummyGame.person

    @ObservationIgnored let session: GameSession<GinRummyGame>

    /// The cards lifted out of the hand, and why the last choice didn't work.
    private struct Selection {
        var newGames = 0
        var cards: Set<Card> = []
        var hint: String?
    }

    private var storedSelection = Selection()

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<GinRummyGame>.Pause? = nil) {
        session = GameSession(saveName: "gin-rummy", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return GinRummyGame(using: &generator)
        } nextStep: { game in
            Self.computerMove(game).map { AutomaticStep(wait: .milliseconds(1000), move: $0) }
        }
    }

    var game: GinRummyGame? { session.game }

    /// The game, only when it's the person's turn to do something.
    var turnGame: GinRummyGame? {
        guard let game, game.turn == Self.person, game.phase != .handOver, game.phase != .gameOver else { return nil }
        return game
    }

    // MARK: Choosing cards and making sets

    private var selection: Selection {
        get { storedSelection.newGames == session.newGames ? storedSelection : Selection(newGames: session.newGames) }
        set { storedSelection = newValue }
    }

    var lifted: Set<Card> { selection.cards }
    var hint: String? { selection.hint }

    /// Lifts a card out of the active hand, or puts it back.
    func lift(_ card: Card) {
        guard game?.activeHand.contains(card) == true else { return }
        selection.hint = nil
        selection.cards.formSymmetricDifference([card])
    }

    func makeSet() { makeSet(addingTo: nil) }

    /// With cards lifted, adds them to the set. Otherwise takes the tapped card out of it.
    func tapSet(_ index: Int, card: Card) {
        if lifted.isEmpty {
            selection.hint = nil
            session.perform { $0.takeFromMeld(card) }
        } else {
            makeSet(addingTo: index)
        }
    }

    private func makeSet(addingTo index: Int?) {
        guard let game else { return }
        let existing = index.map { game.melds[$0] } ?? []
        let cards = Array(lifted)
        if let problem = Self.problem(with: existing + cards) {
            selection.hint = problem
            return
        }
        clearSelection()
        session.perform { try $0.makeMeld(cards, addingTo: index) }
    }

    /// Why these cards aren't a set, in plain words, or nil if they are.
    static func problem(with cards: [Card]) -> String? {
        if cards.isMeld { return nil }
        if cards.count < 3 { return "A set needs at least three cards" }
        if Set(cards.map(\.suit)).count == 1 { return "Those cards are one suit, but not in a row" }
        return "A set is one rank, or a run in one suit"
    }

    private func clearSelection() { selection = Selection(newGames: session.newGames) }

    // MARK: Moves

    func pass() { session.perform { try $0.pass() } }
    func takeDiscard() { session.perform { try $0.takeDiscard() } }
    func drawFromStock() { session.perform { try $0.drawFromStock() } }

    /// The one lifted card, when it's time to discard.
    var cardToDiscard: Card? {
        guard turnGame?.phase == .discard, lifted.count == 1 else { return nil }
        return lifted.first
    }

    func discard() {
        guard let card = cardToDiscard, let game = turnGame else { return }
        guard game.discardable.contains(card) else {
            selection.hint = "You can't throw back the card you just took"
            return
        }
        clearSelection()
        session.perform { try $0.discard(card) }
    }

    /// What would be left over after throwing the lifted card, when that's low enough to go out.
    var knockCount: Int? {
        guard let card = cardToDiscard, let game = turnGame, game.discardable.contains(card) else { return nil }
        let left = game.activeHand.filter { $0 != card }.deadwoodValue
        return left <= GinRummyGame.knockLimit ? left : nil
    }

    func knock() {
        guard let card = cardToDiscard, knockCount != nil else { return }
        clearSelection()
        session.perform { try $0.knock(discarding: card, melds: $0.melds) }
    }

    /// Finished arranging, after Ann went out.
    func layOut() {
        clearSelection()
        session.perform { try $0.layOut(melds: $0.melds) }
    }

    func nextHand() {
        clearSelection()
        session.perform { game in
            var generator = SystemRandomNumberGenerator()
            game.startNextHand(using: &generator)
        }
    }

    // MARK: The computer player

    static func computerMove(_ game: GinRummyGame) -> ((inout GinRummyGame) throws -> Void)? {
        guard game.turn != person else { return nil }
        return move(for: game)
    }

    /// The computer's choice for whoever's turn it is.
    static func move(for game: GinRummyGame) -> ((inout GinRummyGame) throws -> Void)? {
        let view = game.turnView
        switch game.phase {
        case .offerToNonDealer, .offerToDealer:
            return GinRummyComputerPlayer.wantsDiscard(view) ? { try $0.takeDiscard() } : { try $0.pass() }
        case .drawFromStock:
            return { try $0.drawFromStock() }
        case .draw:
            return GinRummyComputerPlayer.wantsDiscard(view) ? { try $0.takeDiscard() } : { try $0.drawFromStock() }
        case .discard:
            if let knock = game.bestKnock,
               GinRummyComputerPlayer.shouldKnock(deadwood: knock.layout.deadwoodValue, view) {
                return { try $0.knock(discarding: knock.discard, melds: knock.layout.melds) }
            }
            return GinRummyComputerPlayer.chooseDiscard(view).map { card in { try $0.discard(card) } }
        case .layOut:
            guard let knocker = game.knockerLayout else { return nil }
            let layout = MeldFinder.best(view.hand, layingOffOnto: knocker.isGin ? [] : knocker.melds)
            return { try $0.layOut(melds: layout.melds) }
        case .handOver, .gameOver:
            return nil
        }
    }
}
