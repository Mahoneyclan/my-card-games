// Connects the Five Hundred rules and computer players to the Five Hundred screen.
import Foundation
import Observation

@MainActor @Observable
final class FiveHundredModel {
    static let person = 0

    @ObservationIgnored let session: GameSession<FiveHundredGame>

    /// Choices made on screen but not played yet.
    private struct Selection {
        var newGames = 0
        var cards: Set<Card> = []
        var isNamingJoker = false
    }

    private var storedSelection = Selection()

    init(storage: any GameStorage, records: RecordBook? = nil, pause: GameSession<FiveHundredGame>.Pause? = nil) {
        session = GameSession(saveName: "five-hundred", storage: storage, records: records, pause: pause) {
            var generator = SystemRandomNumberGenerator()
            return FiveHundredGame(using: &generator)
        } nextStep: { game in
            guard game.turn != Self.person else { return nil }
            return Self.move(for: game).map { AutomaticStep(wait: Self.wait(game.phase), move: $0) }
        }
    }

    var game: FiveHundredGame? { session.game }

    private static func wait(_ phase: FiveHundredGame.Phase) -> Duration {
        switch phase {
        case .bidding: .milliseconds(900)
        case .widow: .milliseconds(3000) // Time to look at the widow.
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
    /// Cards lifted to throw away after picking up the widow.
    var lifted: Set<Card> { selection.cards }
    /// True while choosing which suit a led joker stands for.
    var isNamingJoker: Bool { selection.isNamingJoker }

    var playableCards: Set<Card> {
        guard let game, isYourTurn else { return [] }
        return Set(game.phase == .widow ? game.hands[Self.person] : game.legalCards)
    }

    func call(_ bid: Bid?) {
        guard isYourTurn else { return }
        session.perform { try $0.call(bid) }
    }

    /// Lifts a card to throw away, or plays it, depending on the stage.
    func tap(_ card: Card) {
        guard let game, playableCards.contains(card) else { return }
        if game.phase == .widow {
            selection.cards.formSymmetricDifference([card])
        } else if card == .joker, !game.jokerSuits.isEmpty {
            selection.isNamingJoker.toggle()
        } else {
            clearSelection()
            session.perform { try $0.play(card) }
        }
    }

    func leadJoker(as suit: Suit) {
        guard isNamingJoker else { return }
        clearSelection()
        session.perform { try $0.play(.joker, jokerSuit: suit) }
    }

    var canDiscard: Bool { game?.phase == .widow && isYourTurn && lifted.count == FiveHundredGame.widowSize }

    func discard() {
        guard canDiscard else { return }
        let cards = Array(lifted)
        clearSelection()
        session.perform { try $0.discard(cards) }
    }

    func nextHand() {
        clearSelection()
        session.perform { Self.deal(&$0) }
    }

    private func clearSelection() { selection = Selection(newGames: session.newGames) }

    private static func deal(_ game: inout FiveHundredGame) {
        var generator = SystemRandomNumberGenerator()
        game.startNextHand(using: &generator)
    }

    // MARK: The computer players

    /// What happens next by itself, with the computer choosing for whoever's turn it is.
    static func move(for game: FiveHundredGame) -> ((inout FiveHundredGame) throws -> Void)? {
        switch game.phase {
        case .bidding:
            guard let view = game.biddingView else { return nil }
            let bid = FiveHundredComputerBidder.chooseBid(view)
            return { try $0.call(bid) }
        case .allPassed:
            return { deal(&$0) }
        case .widow:
            guard let bidder = game.bidder, let contract = game.contract else { return nil }
            let cards = FiveHundredComputerBidder.chooseDiscards(game.hands[bidder], contract.strain)
            return { try $0.discard(cards) }
        case .playing:
            guard let view = game.turnView, let card = TrumpComputerPlayer.chooseCard(view) else { return nil }
            let suit = card == .joker ? TrumpComputerPlayer.chooseJokerSuit(view) : nil
            return { try $0.play(card, jokerSuit: suit) }
        case .trickComplete:
            return { $0.collectTrick() }
        case .handOver, .gameOver:
            return nil
        }
    }
}
