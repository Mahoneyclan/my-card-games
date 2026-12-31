// The Cribbage screen. It fills in the shared card table.
import SwiftUI

struct CribbageView: View {
    static let title = "Cribbage"
    static let summary = "Make fifteens, pairs and runs, and race Ann to 121."

    let model: CribbageModel

    var body: some View {
        GameScreen(title: Self.title, rules: CribbageGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game), isPlaying: !isHandOver(game), notice: notice,
                      centre: CribbageCount(game: game)) {
                bottom(game)
            }
        }
    }

    private func isHandOver(_ game: CribbageGame) -> Bool { game.phase == .handOver || game.phase == .gameOver }

    @ViewBuilder
    private func bottom(_ game: CribbageGame) -> some View {
        if isHandOver(game) {
            SideBySideStack {
                ResultPanel(title: game.phase == .gameOver ? TwoPlayers.winnerText(game.winner) : "Hand \(game.handNumber) finished",
                            rows: TwoPlayers.names.indices.map {
                                .init(id: $0, name: TwoPlayers.names[$0], thisHand: game.scores[$0] - game.startingScores[$0], total: game.scores[$0])
                            }, buttonTitle: game.phase == .gameOver ? "New game" : "Next hand",
                            action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
                VStack(spacing: 8) {
                    ForEach(game.counts, id: \.title) { CountedHand(count: $0, starter: game.cutCard) }
                }
            }
        } else {
            if game.phase == .discarding {
                TableButtonRow {
                    Button(game.dealer == CribbageModel.person ? "Put in your crib" : "Put in Ann's crib", action: model.discard)
                        .disabled(!model.canDiscard || !model.isYourTurn)
                }
            }
            HandView(cards: game.hands[CribbageModel.person], playable: model.playableCards, lifted: model.lifted, tap: model.tap)
        }
    }

    private func status(_ game: CribbageGame) -> String {
        switch game.phase {
        case .discarding:
            return model.isYourTurn ? "Tap two cards for \(game.dealer == CribbageModel.person ? "your" : "Ann's") crib" : "Ann is choosing cards for the crib"
        case .playing:
            let next = model.isYourTurn ? "Your turn: play a card" : "Ann is playing"
            if let scored = game.scored { return "\(scored.text). \(next)" }
            guard let passed = game.passed else { return next }
            return "\(passed == 0 ? "You" : "Ann") can't go. \(next)"
        case .roundOver:
            return game.scored?.text ?? ""
        case .handOver, .gameOver:
            guard game.counts.isEmpty else { return "The hands are counted with the \(game.cutCard.name)" }
            return game.scored?.text ?? ""
        }
    }

    private func seats(_ game: CribbageGame) -> [SeatInfo] {
        TwoPlayers.names.indices.map { seat in
            SeatInfo(id: seat, name: TwoPlayers.names[seat], score: String(game.scores[seat]),
                     detail: seat == game.dealer ? "Has the crib" : "\(CribbageGame.target - game.scores[seat]) to go",
                     isTurn: game.turn == seat)
        }
    }
}

/// The middle of the table: the starter, the count so far and the cards that made it.
private struct CribbageCount: View {
    let game: CribbageGame

    var body: some View {
        HStack(alignment: .top, spacing: 4) { // The two columns just fit beside a sideways hand.
            VStack(spacing: 6) {
                Group { if let starter = game.starter { CardView(card: starter) } else { CardBack().accessibilityHidden(true) } }
                    .frame(width: 60)
                Text("Starter").captionUnderCard()
            }
            .frame(width: 76)
            VStack(spacing: 6) {
                Text("Count: \(game.total)").font(.title3.monospacedDigit().bold())
                OverlappedCards(cards: game.round.map(\.card)) { card in
                    let isYours = game.round.contains { $0.card == card && $0.seat == 0 }
                    CardView(card: card)
                        .offset(y: isYours ? 10 : -10) // Towards whoever played it.
                        .accessibilityLabel("\(isYours ? "You" : "Ann") played \(card.name)")
                }
                .frame(height: 76)
            }
            .frame(width: 242) // Room for eight cards, the most there can be.
        }
    }
}

/// A hand or the crib, with where its points came from.
private struct CountedHand: View {
    let count: CribbageGame.Count
    let starter: Card
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        VStack(alignment: .leading, spacing: isSideBySide ? 3 : 6) {
            Text("\(count.title): \(count.points.total)").font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
            HStack(spacing: isSideBySide ? 4 : 6) {
                ForEach(count.cards, id: \.self) { CardView(card: $0).frame(maxWidth: isSideBySide ? 34 : 46) }
                CardView(card: starter).frame(maxWidth: isSideBySide ? 34 : 46).padding(.leading, 10).accessibilityLabel("Starter, \(starter.name)")
            }
            Text(count.points.summary).font(.footnote)
        }
        .frame(maxWidth: 360, alignment: .leading)
    }
}

private extension CribbageGame.Count {
    var title: String { isCrib ? (seat == 0 ? "Your crib" : "Ann's crib") : (seat == 0 ? "Your hand" : "Ann's hand") }
}

private extension CribbageGame.Scored {
    /// Such as "Ann scores 4: fifteen 2, pair 2".
    var text: String { "\(seat == 0 ? "You score" : "Ann scores") \(points.total): \(points.summary)" }
}

private extension [CribbagePoints] {
    /// The same reasons together, such as "3 fifteens 6, pair 2".
    var summary: String {
        guard !isEmpty else { return "Nothing" }
        var reasons: [CribbagePoints.Reason] = []
        for item in self where !reasons.contains(item.reason) { reasons.append(item.reason) }
        return reasons.map { reason in
            let matching = filter { $0.reason == reason }
            return "\(matching.count == 1 ? reason.name : "\(matching.count) \(reason.name)s") \(matching.total)"
        }.formatted(.list(type: .and, width: .narrow))
    }
}

private extension CribbagePoints.Reason {
    var name: String {
        switch self {
        case .fifteen: "fifteen"
        case .thirtyOne: "thirty-one"
        case .pair: "pair"
        case .threeOfAKind: "three of a kind"
        case .fourOfAKind: "four of a kind"
        case .run: "run"
        case .flush: "flush"
        case .nob: "matching jack"
        case .heels: "jack turned up"
        case .last: "last card"
        }
    }
}
