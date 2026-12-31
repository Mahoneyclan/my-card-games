// The Canasta screen. It fills in the shared card table.
import SwiftUI

struct CanastaView: View {
    static let title = "Canasta"
    static let summary = "Build sets of seven with Ben as your partner. First side to 5,000 wins."

    let model: CanastaModel

    private static let mySide = Seats.side(of: CanastaModel.person)

    var body: some View {
        GameScreen(title: Self.title, rules: CanastaGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game), teams: TeamScores(scores: game.scores),
                      isPlaying: game.result == nil, notice: notice, centre: piles(game)) {
                if let result = game.result { results(game, result) } else { playing(game) }
            }
        }
    }

    private func piles(_ game: CanastaGame) -> some View {
        PilesView(stockCount: game.stock.count, topDiscard: game.discards.last,
                  discardTitle: "\(game.isFrozenForAll ? "Frozen" : "Discards"): \(game.discards.count)",
                  takeHint: "Takes the whole pile, using the cards you've lifted",
                  canDraw: model.canDraw, canTake: model.canTakePile, draw: model.draw, take: model.takePile)
    }

    @ViewBuilder
    private func playing(_ game: CanastaGame) -> some View {
        let mine = model.turnGame
        TableButtonRow {
            Button("Make set", action: model.makeSet).disabled(mine == nil || model.lifted.count < 3)
            if model.canEndHand {
                Button("End hand", action: model.endHand)
            } else if model.canGoOut {
                Button("Go out", action: model.goOut)
            } else {
                Button("Discard", action: model.discard).disabled(!model.canDiscard)
            }
        }
        HandColumnsView(columns: game.hands[CanastaModel.person].columnsForCanasta, lifted: model.lifted,
                        drawn: Set(mine?.drawn ?? []), tap: model.lift)
        SideBySideStack {
            CanastaSetsView(title: Seats.sideNames[Self.mySide], note: openingNote(game), sets: game.sets[Self.mySide],
                            redThreeCount: game.redThrees[Self.mySide].count,
                            laidNow: Set(mine?.laidThisTurn ?? []), isAdding: !model.lifted.isEmpty,
                            tap: mine == nil ? nil : { model.tapSet($0) })
            CanastaSetsView(title: Seats.sideNames[1 - Self.mySide], sets: game.sets[1 - Self.mySide],
                            redThreeCount: game.redThrees[1 - Self.mySide].count)
        }
    }

    /// How far your side is from its first sets.
    private func openingNote(_ game: CanastaGame) -> String? {
        guard !game.hasOpened[Self.mySide] else { return nil }
        let needed = CanastaGame.openingMinimum(score: game.scores[Self.mySide])
        let points = game.sets[Self.mySide].reduce(0) { $0 + $1.cards.canastaPoints }
        return "First sets: \(points) of \(needed) points"
    }

    @ViewBuilder
    private func results(_ game: CanastaGame, _ result: CanastaGame.HandResult) -> some View {
        ResultPanel(title: resultTitle(game), nameHeading: "Side", rows: Seats.sideNames.indices.map {
            .init(id: $0, name: Seats.sideNames[$0], thisHand: result.sides[$0].total, total: game.scores[$0])
        }, buttonTitle: game.phase == .gameOver ? "New game" : "Next hand",
           action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        SideBySideStack {
            ForEach(Seats.sideNames.indices, id: \.self) { side in
                VStack(alignment: .leading, spacing: 4) {
                    Text(Seats.sideNames[side]).font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
                    Text(breakdown(result.sides[side])).font(.footnote)
                }
                .frame(maxWidth: CardGrid.maxWidth, alignment: .leading)
            }
        }
    }

    private func breakdown(_ score: CanastaSideScore) -> String {
        let parts = [("Cards", score.cards), ("canastas", score.canastas), ("red 3s", score.redThrees),
                     ("going out", score.goingOut), ("left in hand", -score.leftInHand)]
        return parts.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
    }

    private func resultTitle(_ game: CanastaGame) -> String {
        guard let side = game.winningSide else { return "Hand \(game.handNumber) finished" }
        return "\(Seats.sideNames[side]) win!"
    }

    private func status(_ game: CanastaGame) -> String {
        if let result = game.result {
            guard let seat = result.wentOut else { return "The stock ran out, so the hand is over" }
            return "\(Seats.names[seat]) went out\(result.isConcealed ? " in one turn, for a double bonus" : "")"
        }
        if let hint = model.hint { return hint }
        guard model.turnGame != nil else {
            return "\(Seats.names[game.turn]) \(game.tookPile ? "took the discards" : "is playing")"
        }
        if model.canEndHand { return "The stock is empty. Take the discards, or end the hand" }
        if game.phase == .draw {
            return model.canTakePile ? "Your turn: draw, or take the discards" : "Your turn: draw from the stock"
        }
        if model.canGoOut { return "Every card is in a set. You can go out" }
        if !game.tookPile, let card = game.drawn.first { return "You drew the \(card.name). Make sets, then discard" }
        return "Make any sets you can, then discard one card"
    }

    private func seats(_ game: CanastaGame) -> [SeatInfo] {
        Seats.names.indices.map { seat in
            let count = game.hands[seat].count
            return SeatInfo(id: seat, name: Seats.names[seat], detail: "\(count) card\(count == 1 ? "" : "s")",
                            isTurn: game.result == nil && game.turn == seat)
        }
    }
}
