// The Oh Hell screen. It fills in the shared card table.
import SwiftUI

struct OhHellView: View {
    static let title = "Oh Hell"
    static let summary = "Bid how many tricks you'll win, then win exactly that many."

    let model: OhHellModel

    var body: some View {
        GameScreen(title: Self.title, rules: OhHellGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game), isPlaying: !isHandOver(game), notice: notice) {
                bottom(game)
            }
        }
    }

    private func isHandOver(_ game: OhHellGame) -> Bool { game.phase == .handOver || game.phase == .gameOver }

    @ViewBuilder
    private func bottom(_ game: OhHellGame) -> some View {
        let hand = game.hands[OhHellModel.person]
        switch game.phase {
        case .bidding:
            // A new game must not start with a number chosen in the old one.
            TrickBidPanel(legalBids: game.legalBids, bid: model.bid) { trumpLine(game) }
                .id(model.session.newGames)
                .disabled(!model.isYourTurn)
            HandView(cards: hand, playable: Set(hand), tap: model.play)
        case .playing, .trickComplete:
            trumpLine(game)
            HandView(cards: hand, playable: model.playableCards, tap: model.play)
        case .handOver, .gameOver:
            ResultPanel(title: game.phase == .gameOver ? Seats.winnerText(game.winners) : "Hand \(game.handNumber) of \(OhHellGame.handCount) finished",
                        rows: rows(game), buttonTitle: game.phase == .gameOver ? "New game" : "Next hand",
                        action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        }
    }

    /// The turned-up card, what it means and how far through the game this is.
    private func trumpLine(_ game: OhHellGame) -> some View {
        HStack(spacing: 12) {
            if let upcard = game.upcard {
                CardView(card: upcard).frame(width: 46)
                    .accessibilityLabel("Turned up: \(upcard.name)")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(game.trumps.map { "Trumps are \($0.name)" } ?? "No trumps this hand").bold()
                Text("Hand \(game.handNumber) of \(OhHellGame.handCount)")
            }
            .font(.subheadline)
        }
    }

    private func status(_ game: OhHellGame) -> String {
        switch game.phase {
        case .bidding:
            guard let turn = game.turn, turn != OhHellModel.person else { return "Your turn: how many tricks will you win?" }
            return "\(Seats.names[turn]) is bidding"
        case .playing:
            guard model.isYourTurn else { return "\(Seats.names[game.trick.nextSeat]) is playing" }
            return game.trick.prompt(legalCards: game.legalCards)
        case .trickComplete:
            guard let winner = game.winningSeat else { return "" }
            return winner == OhHellModel.person ? "You take the trick" : "\(Seats.names[winner]) takes the trick"
        case .handOver, .gameOver:
            let won = game.tricksWon[OhHellModel.person]
            guard let bid = game.bids[OhHellModel.person] else { return "" }
            return bid == won ? "You bid \(bid) and won exactly \(won)" : "You bid \(bid) but won \(won), so you don't score"
        }
    }

    private func seats(_ game: OhHellGame) -> [SeatInfo] {
        Seats.names.indices.map { seat in
            SeatInfo(id: seat, name: Seats.names[seat], score: String(game.scores[seat]), detail: detail(game, seat),
                     card: game.trick.card(from: seat), isTurn: game.turn == seat,
                     isWinner: game.phase == .trickComplete && game.winningSeat == seat)
        }
    }

    private func detail(_ game: OhHellGame, _ seat: Int) -> String {
        guard let bid = game.bids[seat] else { return seat == game.dealer ? "Dealer" : " " }
        return game.phase == .bidding ? "Bid \(bid)" : "\(game.tricksWon[seat]) of \(bid)"
    }

    private func rows(_ game: OhHellGame) -> [ResultPanel.Row] {
        Seats.names.indices.map {
            .init(id: $0, name: Seats.names[$0], thisHand: game.handScores[$0], total: game.scores[$0])
        }
    }
}

/// A button for each number of tricks, then Bid to confirm.
private struct TrickBidPanel<Heading: View>: View {
    let legalBids: ClosedRange<Int>
    let bid: (Int) -> Void
    @ViewBuilder let heading: Heading
    @State private var chosen: Int?
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 10) {
            // On a sideways phone Bid goes beside the heading, so all of a big hand can be seen.
            if height == .compact && !textSize.isAccessibilitySize {
                HStack(spacing: 24) { heading; bidButton }
                numbers
            } else {
                heading
                numbers
                bidButton
            }
        }
    }

    private var numbers: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
            ForEach(legalBids, id: \.self) { number in
                Button("\(number)") { chosen = number }
                    .buttonStyle(ChoiceStyle(isChosen: chosen == number))
                    .accessibilityLabel(number == 1 ? "1 trick" : "\(number) tricks")
            }
        }
        .frame(maxWidth: min(420, CGFloat(legalBids.count) * 53)) // Only as wide as a few buttons need, so they stay centred.
    }

    private var bidButton: some View {
        Button(chosen.map { "Bid \($0)" } ?? "Bid") { if let chosen { bid(chosen) } }
            .buttonStyle(TableButtonStyle())
            .disabled(chosen == nil)
    }
}
