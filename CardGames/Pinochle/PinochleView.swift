// The Pinochle screen. It fills in the shared card table.
import SwiftUI

struct PinochleView: View {
    static let title = "Pinochle"
    static let summary = "Win tricks and claim melds. First to 1,000 wins."

    let model: PinochleModel

    var body: some View {
        GameScreen(title: Self.title, rules: PinochleGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game), isPlaying: game.result == nil, notice: notice,
                      centre: PinochleTable(game: game)) {
                bottom(game)
            }
        }
    }

    @ViewBuilder
    private func bottom(_ game: PinochleGame) -> some View {
        if let result = game.result {
            PinochleScoreSheet(game: game, result: result,
                               action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        } else {
            if model.isYourTurn, game.phase == .melding { choices(game) }
            HandView(cards: game.hands[PinochleModel.person], playable: model.playableCards, tap: model.play)
            if !game.isPlayOut {
                SideBySideStack {
                    ShownCards(title: "Your melded cards", cards: game.shownCards(of: 0))
                    ShownCards(title: "Ann's melded cards", cards: game.shownCards(of: 1))
                }
            }
        }
    }

    /// One button for each thing that can be claimed, then Draw.
    private func choices(_ game: PinochleGame) -> some View {
        MeldChoices {
            if game.nineToShow != nil {
                Button("Show the 9 of trumps: \(PinochleGame.ninePoints)", action: model.showNine)
            }
            ForEach(game.availableMelds, id: \.self) { meld in
                Button("\(meld.title): \(meld.kind.points)") { model.claim(meld) }
            }
            Button("Draw", action: model.draw)
        }
        .buttonStyle(TableButtonStyle())
        .minimumScaleFactor(0.4)
    }

    private func status(_ game: PinochleGame) -> String {
        switch game.phase {
        case .playing:
            guard model.isYourTurn else { return "Ann is playing" }
            guard let led = game.trick.first else { return "Your turn: lead any card" }
            guard game.isPlayOut, let suit = led.suit else { return "Your turn: play any card" }
            guard game.legalCards.contains(where: { $0.suit == suit }) else { return "Your turn: no \(suit.name), play any card" }
            return game.legalCards.contains { game.beats($0, led) } && suit == game.trumps ? "Your turn: beat Ann's trump" : "Your turn: follow \(suit.name)"
        case .trickComplete:
            return game.trickWinner == PinochleModel.person ? "You take the trick" : "Ann takes the trick"
        case .melding:
            if model.isYourTurn {
                if game.hasMelded, let last = game.melds[0].last { return "\(last.title) for \(last.kind.points)" }
                return game.availableMelds.isEmpty && game.nineToShow == nil ? "Drawing cards" : "Claim something, or draw"
            }
            if game.hasMelded, let last = game.melds[1].last { return "Ann claims: \(last.title) for \(last.kind.points)" }
            return "Ann won the trick"
        case .handOver, .gameOver:
            return "First to \(game.target) wins"
        }
    }

    private func seats(_ game: PinochleGame) -> [SeatInfo] {
        TwoPlayers.names.indices.map { seat in
            SeatInfo(id: seat, name: TwoPlayers.names[seat], score: String(game.scores[seat]),
                     detail: game.result == nil ? "Melds \(game.meldPoints[seat]), tricks \(game.taken[seat].count / 2)" : "of \(game.target)",
                     isTurn: game.turn == seat, isWinner: game.phase == .trickComplete && game.trickWinner == seat)
        }
    }
}

/// The middle of the table: what's left to draw, then the two cards in the trick.
private struct PinochleTable: View {
    let game: PinochleGame

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 6) {
                if let upcard = game.upcard {
                    CardView(card: upcard).frame(width: 60).accessibilityLabel("Turned up: \(upcard.name)")
                } else {
                    Image(systemName: game.trumps.symbolName)
                        .font(.title)
                        .foregroundStyle(game.trumps.colour)
                        .frame(width: 60, height: 84)
                        .background(.white, in: .rect(cornerRadius: 6))
                        .accessibilityHidden(true)
                }
                Text("Trumps: \(game.trumps.name)").captionUnderCard()
                Text(game.isPlayOut ? "No stock left" : "Stock: \(game.stock.count)").captionUnderCard()
            }
            .frame(width: 110)
            ForEach([game.leader, TwoPlayers.other(than: game.leader)], id: \.self) { seat in
                let index = seat == game.leader ? 0 : 1, isWinner = game.trickWinner == seat
                VStack(spacing: 6) {
                    Group {
                        if game.trick.indices.contains(index) {
                            CardView(card: game.trick[index])
                                .brightness(game.trickWinner != nil && !isWinner ? -0.35 : 0)
                                .overlay { if isWinner { RoundedRectangle(cornerRadius: 6).stroke(.yellow, lineWidth: 4) } }
                        } else {
                            EmptyCardSpace()
                        }
                    }
                    .frame(width: 60)
                    Text(TwoPlayers.names[seat]).font(.caption)
                }
            }
        }
    }
}

/// The claim buttons: a column, or two across on a sideways phone.
private struct MeldChoices<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        if isSideBySide {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) { content }
        } else {
            VStack(spacing: 8) { content }
        }
    }
}

/// Cards everyone has seen because they were melded.
private struct ShownCards: View {
    let title: String
    let cards: [Card]

    var body: some View {
        if !cards.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.caption.bold()).accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 36, maximum: 40), spacing: 4)], alignment: .leading, spacing: 4) {
                    ForEach(cards, id: \.self) { CardView(card: $0) }
                }
            }
            .frame(maxWidth: CardGrid.maxWidth, alignment: .leading)
        }
    }
}

/// Both players' points after a hand, one line for each reason.
private struct PinochleScoreSheet: View {
    let game: PinochleGame
    let result: PinochleGame.HandResult
    let action: () -> Void

    var body: some View {
        ResultCard(title: game.phase == .gameOver ? TwoPlayers.winnerText(game.winner) : "Hand \(game.handNumber) finished",
                   buttonTitle: game.phase == .gameOver ? "New game" : "Next hand", action: action) {
            TwoPlayerHeading()
            TwoPlayerLine(name: "Melds", values: result.meldPoints)
            TwoPlayerLine(name: "Tricks", values: result.trickPoints)
            TwoPlayerLine(name: "Total", values: game.scores, isTotal: true)
        }
    }
}
