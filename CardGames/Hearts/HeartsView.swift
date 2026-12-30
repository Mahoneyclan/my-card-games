// The Hearts screen, for both versions. It fills in the shared card table.
import SwiftUI

struct HeartsView: View {
    static let title = "Hearts"
    static let summary = "Avoid taking hearts, or play Black Lady, where the queen of spades costs 13."

    let model: HeartsModel

    private static let names = ["You", "Ann", "Ben", "Cam"]

    var body: some View {
        let variant = model.game?.variant ?? .basic
        GameScreen(title: variant.title, rules: variant.rules, session: model.session, newGameChoices: choices) { game, notice in
            CardTable(status: status(game), seats: seats(game),
                      isPlaying: game.phase == .playing || game.phase == .trickComplete, notice: notice) {
                bottom(game)
            }
        }
    }

    private var choices: [NewGameChoice] {
        HeartsVariant.allCases.map { variant in NewGameChoice(title: variant.choice) { model.newGame(variant) } }
    }

    @ViewBuilder
    private func bottom(_ game: HeartsGame) -> some View {
        switch game.phase {
        case .playing, .trickComplete:
            HandView(cards: game.hands[HeartsModel.person], playable: model.playableCards, tap: model.play)
        case .handOver:
            ResultPanel(title: "Hand \(game.handNumber) finished", rows: rows(game),
                        buttonTitle: "Next hand", action: model.nextHand)
        case .gameOver:
            ResultPanel(title: winnerText(game), rows: rows(game),
                        buttonTitle: "New game", action: { model.newGame(game.variant) })
        }
    }

    private func status(_ game: HeartsGame) -> String {
        switch game.phase {
        case .playing:
            guard let turn = game.turn, turn == HeartsModel.person else {
                return "\(Self.names[game.trick.nextSeat]) is playing"
            }
            guard let suit = game.trick.ledSuit else { return "Your turn: lead any card" }
            let canFollow = game.legalCards.contains { $0.suit == suit }
            return canFollow ? "Your turn: follow \(suit.name)" : "Your turn: no \(suit.name), play any card"
        case .trickComplete:
            guard let winner = game.trick.winningSeat else { return "" }
            let points = game.trick.cards.reduce(0) { $0 + game.variant.penalty(for: $1) }
            let taker = winner == HeartsModel.person ? "You take" : "\(Self.names[winner]) takes"
            return points == 0 ? "\(taker) the trick" : "\(taker) the trick: +\(points)"
        case .handOver, .gameOver:
            return sweepText(game) ?? "Lowest score wins. The game ends at \(HeartsGame.targetScore)."
        }
    }

    private func seats(_ game: HeartsGame) -> [SeatInfo] {
        let isHandOver = game.phase == .handOver || game.phase == .gameOver
        return Self.names.indices.map { seat in
            SeatInfo(id: seat, name: Self.names[seat], score: String(game.scores[seat]),
                     detail: isHandOver ? "total" : "+\(game.handPenalties[seat]) this hand",
                     card: game.trick.card(from: seat), isTurn: game.turn == seat,
                     isWinner: game.phase == .trickComplete && game.trick.winningSeat == seat)
        }
    }

    private func rows(_ game: HeartsGame) -> [ResultPanel.Row] {
        Self.names.indices.map {
            .init(id: $0, name: Self.names[$0], thisHand: game.handScores[$0], total: game.scores[$0])
        }
    }

    private func sweepText(_ game: HeartsGame) -> String? {
        guard let sweeper = game.sweeper else { return nil }
        let taken = game.variant == .basic ? "every heart" : "every heart and the queen of spades"
        return "\(Self.names[sweeper]) took \(taken)! Everyone else scores \(game.variant.pointsPerHand)."
    }

    private func winnerText(_ game: HeartsGame) -> String {
        if game.winners == [HeartsModel.person] { return "You win!" }
        let names = game.winners.map { Self.names[$0] }.formatted(.list(type: .and))
        return game.winners.count == 1 ? "\(names) wins" : "It's a tie: \(names)"
    }
}

extension HeartsVariant {
    var title: String {
        switch self {
        case .basic: "Hearts"
        case .blackLady: "Black Lady"
        }
    }

    /// Its button when starting a new game.
    var choice: String {
        switch self {
        case .basic: "Hearts"
        case .blackLady: "Black Lady (queen of spades costs 13)"
        }
    }
}
