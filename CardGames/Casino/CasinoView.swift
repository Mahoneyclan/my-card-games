// The Casino screen. It fills in the shared card table.
import SwiftUI

struct CasinoView: View {
    static let title = "Casino"
    static let summary = "Match and add up cards to take them from the table. First to 21 wins."

    let model: CasinoModel

    var body: some View {
        GameScreen(title: Self.title, rules: CasinoGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game), isPlaying: game.phase == .playing, notice: notice,
                      centre: CasinoTable(game: game, model: model)) {
                bottom(game)
            }
        }
    }

    @ViewBuilder
    private func bottom(_ game: CasinoGame) -> some View {
        if game.phase == .playing {
            // Always there, so your hand doesn't move.
            TableButtonRow {
                if model.moves.isEmpty {
                    Button(model.lifted == nil ? "Tap one of your cards" : "Those don't go together") {}.disabled(true)
                }
                ForEach(model.moves, id: \.self) { move in Button(move.title) { model.play(move) } }
            }
            HandView(cards: game.hands[CasinoModel.person], playable: model.isYourTurn ? Set(game.hands[CasinoModel.person]) : [],
                     lifted: Set([model.lifted].compactMap { $0 }), tap: model.lift)
            StockCount(count: game.stock.count, isUnderHand: true)
        } else {
            CasinoScoreSheet(game: game, action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        }
    }

    private func status(_ game: CasinoGame) -> String {
        if game.phase != .playing { return "First to \(CasinoGame.target) wins" }
        let next = model.isYourTurn ? "Your turn" : "Ann is playing"
        guard let last = game.last, last.seat != CasinoModel.person || !model.isYourTurn else { return next }
        return "\(last.text). \(next)"
    }

    private func seats(_ game: CasinoGame) -> [SeatInfo] {
        TwoPlayers.names.indices.map { seat in
            SeatInfo(id: seat, name: TwoPlayers.names[seat], score: String(game.scores[seat]),
                     detail: "Taken \(game.captured[seat].count)", isTurn: game.turn == seat)
        }
    }
}

/// The cards on the table, with builds first. Tap them to choose what your card goes with.
private struct CasinoTable: View {
    let game: CasinoGame
    let model: CasinoModel
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        VStack(spacing: 8) {
            if !game.builds.isEmpty {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: min(2, game.builds.count)), spacing: 8) {
                    ForEach(game.builds.indices, id: \.self) { index in
                        BuildButton(build: game.builds[index], isPicked: model.pickedBuilds.contains(index)) { model.pick(build: index) }
                    }
                }
            }
            HandGrid(minimumWidth: isSideBySide ? 40 : 46, maximumWidth: isSideBySide ? 46 : 54, rowSpacing: 8) {
                ForEach(game.loose, id: \.self) { card in
                    Button { model.pick(card) } label: {
                        CardView(card: card)
                            .overlay { if model.pickedLoose.contains(card) { RoundedRectangle(cornerRadius: 6).stroke(.yellow, lineWidth: 4) } }
                    }
                    .buttonStyle(CardButtonStyle())
                    .accessibilityAddTraits(model.pickedLoose.contains(card) ? .isSelected : [])
                }
            }
            StockCount(count: game.stock.count, isUnderHand: false)
        }
        .frame(maxWidth: 360, minHeight: isSideBySide ? nil : 176)
        .disabled(model.lifted == nil)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("On the table")
    }
}

/// Under the table, or under your hand on a sideways phone.
private struct StockCount: View {
    let count: Int
    let isUnderHand: Bool
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        if isUnderHand == isSideBySide { Text("Stock: \(count)").font(.caption) }
    }
}

private struct BuildButton: View {
    let build: CasinoBuild
    let isPicked: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: 4) {
                OverlappedCards(cards: build.cards) { CardView(card: $0) }
                .padding(3)
                .overlay { RoundedRectangle(cornerRadius: 8).stroke(isPicked ? .yellow : .white.opacity(0.6), lineWidth: isPicked ? 4 : 1) }
                Text("\(owner) \(build.value)\(build.groups.count > 1 ? "s" : "")").font(.caption.bold())
            }
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(owner) build of \(build.value): \(build.cards.map(\.name).formatted())")
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
    }

    private var owner: String { build.owner == CasinoModel.person ? "Your" : "Ann's" }
}

/// Both players' points after a hand, one line for each reason.
private struct CasinoScoreSheet: View {
    let game: CasinoGame
    let action: () -> Void

    var body: some View {
        let points = TwoPlayers.names.indices.map(game.points(for:))
        ResultCard(title: game.phase == .gameOver ? TwoPlayers.winnerText(game.winner) : "Hand \(game.handNumber) finished",
                   buttonTitle: game.phase == .gameOver ? "New game" : "Next hand", action: action) {
            TwoPlayerHeading()
            TwoPlayerLine(name: "Most cards", values: points.map(\.cards))
            TwoPlayerLine(name: "Most spades", values: points.map(\.spades))
            TwoPlayerLine(name: "10 of diamonds", values: points.map(\.bigCasino))
            TwoPlayerLine(name: "2 of spades", values: points.map(\.littleCasino))
            TwoPlayerLine(name: "Aces", values: points.map(\.aces))
            TwoPlayerLine(name: "Sweeps", values: points.map(\.sweeps))
            TwoPlayerLine(name: "Total", values: game.scores, isTotal: true)
        }
    }
}

private extension CasinoMove {
    var title: String {
        switch kind {
        case .take: "Take"
        case .build(let value): "Build \(value)"
        case .leave: "Leave it"
        }
    }
}

private extension CasinoGame.Played {
    /// Such as "Ann took 3 cards with the 9 of clubs".
    var text: String {
        let who = TwoPlayers.names[seat]
        if let built { return "\(who) built \(built) with the \(card.name)" }
        if taken.isEmpty { return "\(who) left the \(card.name)" }
        let count = taken.count - 1
        return "\(who) took \(count == 1 ? "1 card" : "\(count) cards") with the \(card.name)\(isSweep ? ", a sweep" : "")"
    }
}
