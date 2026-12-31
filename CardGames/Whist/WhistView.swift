// The Whist screen. It fills in the shared card table.
import SwiftUI

struct WhistView<Footer: View>: View {
    let model: WhistModel
    /// Below your cards, so they never move.
    @ViewBuilder let footer: Footer

    var body: some View {
        GameScreen(title: WhistVersion.whist.title, rules: WhistGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game), teams: TeamScores(scores: game.scores, trumps: game.trumps),
                      isPlaying: game.result == nil, notice: notice) {
                bottom(game)
                footer
            }
        }
    }

    @ViewBuilder
    private func bottom(_ game: WhistGame) -> some View {
        if let result = game.result {
            WhistScoreSheet(game: game, result: result,
                            action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        } else {
            trumpLine(game)
            HandView(cards: game.hands[WhistModel.person], playable: model.playableCards, tap: model.play)
        }
    }

    /// The turned-up card, whose it is, and how the hand and the rubber are going.
    private func trumpLine(_ game: WhistGame) -> some View {
        HStack(spacing: 12) {
            CardView(card: game.upcard).frame(width: 46)
                .accessibilityLabel("Turned up: \(game.upcard.name)")
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Seats.names[game.dealer]) dealt and turned up \(game.upcard.suit?.name ?? "trumps")").bold()
                Text(Seats.sideNames.indices.map { "\(Seats.sideNames[$0]): \(game.tricks(forSide: $0))" }.joined(separator: "   "))
                    .accessibilityLabel("Tricks. " + Seats.sideNames.indices.map { "\(Seats.sideNames[$0]): \(game.tricks(forSide: $0))" }.joined(separator: ", "))
                Text(gameText(game))
            }
            .font(.subheadline)
        }
    }

    /// Such as "Game 2. Ann and Cam won game 1".
    private func gameText(_ game: WhistGame) -> String {
        switch (game.gamesWon[0], game.gamesWon[1]) {
        case (0, 0): "Game 1, first to \(WhistGame.target)"
        case (1, 1): "Game 3, with one game each"
        case (let ours, _): "Game 2. \(Seats.sideNames[ours > 0 ? 0 : 1]) won game 1"
        }
    }

    private func status(_ game: WhistGame) -> String {
        switch game.phase {
        case .playing:
            guard model.isYourTurn, let table = game.table else { return "\(Seats.names[game.trick.nextSeat]) is playing" }
            return table.prompt(legalCards: game.legalCards)
        case .trickComplete:
            guard let winner = game.table?.winningSeat else { return "" }
            return winner == WhistModel.person ? "You take the trick" : "\(Seats.names[winner]) takes the trick"
        case .handOver, .gameOver:
            let side = game.tricks(forSide: 0) > WhistGame.book ? 0 : 1
            return "\(Seats.sideNames[side]) won \(game.tricks(forSide: side)) of the \(WhistGame.handSize) tricks"
        }
    }

    private func seats(_ game: WhistGame) -> [SeatInfo] {
        Seats.names.indices.map { seat in
            SeatInfo(id: seat, name: Seats.names[seat],
                     detail: game.tricksWon[seat] == 1 ? "1 trick" : "\(game.tricksWon[seat]) tricks",
                     card: game.trick.card(from: seat), isTurn: game.turn == seat,
                     isWinner: game.phase == .trickComplete && game.table?.winningSeat == seat)
        }
    }
}

/// Both sides' points after a hand, one line for each reason, with the bonuses when a game is won.
private struct WhistScoreSheet: View {
    let game: WhistGame
    let result: WhistGame.HandResult
    let action: () -> Void

    var body: some View {
        ResultCard(title: title, buttonTitle: buttonTitle, action: action) {
            Group {
                GridRow {
                    Text("Points").gridColumnAlignment(.leading)
                    ForEach(Seats.sideNames, id: \.self) { Text($0).gridColumnAlignment(.trailing) }
                }
                .font(.subheadline.bold())
                line("Tricks over six", result.trickPoints)
                line("Honours", result.honourPoints)
                line("This game", game.scores, isTotal: true)
                if let finished = result.finished {
                    Divider()
                    line("Game bonus", bonus(finished.bonus, to: finished.winner))
                    if finished.rubberBonus > 0 { line("Match bonus", bonus(finished.rubberBonus, to: finished.winner)) }
                    line(game.phase == .gameOver ? "Final total" : "Total so far", game.totals, isTotal: true)
                }
            }
            // Three columns can't fit the very largest text, so it stops growing here instead of cutting words short.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private func line(_ name: String, _ points: [Int], isTotal: Bool = false) -> some View {
        GridRow {
            Text(name)
            ForEach(points.indices, id: \.self) { side in
                if isTotal { Text("\(points[side])") } else { Text(points[side], format: .number.sign(strategy: .always())) }
            }
        }
        .fontWeight(isTotal ? .bold : .regular)
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name). " + points.indices.map { "\(Seats.sideNames[$0]): \(points[$0])" }.joined(separator: ", "))
    }

    private func bonus(_ points: Int, to winner: Int) -> [Int] { [0, 1].map { $0 == winner ? points : 0 } }

    private var title: String {
        if game.phase == .gameOver { return game.winningSide.map { "\(Seats.sideNames[$0]) win!" } ?? "It's a tie" }
        guard let finished = result.finished else { return "Hand \(game.handNumber) finished" }
        return "\(Seats.sideNames[finished.winner]) win game \(game.gameNumber)"
    }

    private var buttonTitle: String {
        if game.phase == .gameOver { return "New game" }
        return result.finished == nil ? "Next hand" : "Next game"
    }
}
