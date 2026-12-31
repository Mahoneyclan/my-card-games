// The Gin Rummy screen. It fills in the shared card table.
import SwiftUI

struct GinRummyView: View {
    static let title = "Gin Rummy"
    static let summary = "Collect groups and runs, then knock before Ann does."

    let model: GinRummyModel

    private static let names = ["You", "Ann"]

    var body: some View {
        GameScreen(title: Self.title, rules: GinRummyGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game), isPlaying: game.result == nil, notice: notice,
                      centre: piles(game)) {
                if let result = game.result {
                    results(game, result)
                } else {
                    playing(game)
                }
            }
        }
    }

    private func piles(_ game: GinRummyGame) -> some View {
        PilesView(stockCount: game.stock.count, topDiscard: game.topDiscard,
                  canDraw: model.turnGame?.canDrawFromStock == true, canTake: model.turnGame?.canTakeDiscard == true,
                  draw: model.drawFromStock, take: model.takeDiscard)
    }

    @ViewBuilder
    private func playing(_ game: GinRummyGame) -> some View {
        let mine = model.turnGame
        TableButtonRow {
            if mine?.canPass == true {
                Button("Pass", action: model.pass)
            }
            Button("Make set", action: model.makeSet).disabled(model.lifted.count < 3)
            if mine?.phase == .layOut {
                Button("Done", action: model.layOut)
            } else {
                Button("Discard", action: model.discard).disabled(model.cardToDiscard == nil)
            }
            if let count = model.knockCount {
                Button(count == 0 ? "Go gin!" : "Knock", action: model.knock)
                    .accessibilityHint("Discards the lifted card and ends the hand with \(count) left over")
            }
        }
        HandView(cards: game.activeHand, playable: Set(game.activeHand), lifted: model.lifted,
                 drawn: Set([mine?.drawnCard].compactMap { $0 }), tap: model.lift)
        SetsView(sets: game.melds, isAdding: !model.lifted.isEmpty, drawn: mine?.drawnCard, tap: model.tapSet)
        if let anns = game.knockerLayout, mine != nil {
            ShownHandView(title: "Ann: \(anns.deadwoodValue) left over", layout: anns)
        }
    }

    @ViewBuilder
    private func results(_ game: GinRummyGame, _ result: GinRummyGame.HandResult) -> some View {
        ResultPanel(title: resultTitle(game), rows: Self.names.indices.map {
            .init(id: $0, name: Self.names[$0], thisHand: result.winner == $0 ? result.points : 0,
                  total: game.finalScores[$0])
        }, buttonTitle: game.phase == .gameOver ? "New game" : "Next hand",
           action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        SideBySideStack {
            ForEach(Self.names.indices, id: \.self) { seat in
                let layout = result.layouts[seat]
                ShownHandView(title: "\(Self.names[seat]): \(layout.deadwoodValue) left over", layout: layout,
                              laidOffTitle: seat == GinRummyModel.person ? "Added to Ann's sets" : "Added to your sets")
            }
        }
    }

    private func status(_ game: GinRummyGame) -> String {
        if let result = game.result { return resultStatus(game, result) }
        if let hint = model.hint { return hint }
        guard let mine = model.turnGame else {
            return game.phase == .layOut ? "Ann is laying out her cards" : "Ann is playing"
        }
        switch mine.phase {
        case .offerToNonDealer, .offerToDealer:
            return "Tap the face-up card to take it, or pass"
        case .drawFromStock:
            return "You both passed: draw from the stock"
        case .draw:
            return "Your turn: draw from either pile"
        case .discard:
            if let count = model.knockCount {
                return count == 0 ? "Everything is in a set: go gin!" : "Discard, or knock with \(count) left over"
            }
            let drawn = mine.drawnCard.map { "You drew the \($0.name). " } ?? ""
            return drawn + "Tap a card, then Discard"
        case .layOut:
            let isGin = mine.knockerLayout?.isGin == true
            return "Ann \(isGin ? "went gin" : "knocked"). Finish your sets, then tap Done"
        case .handOver, .gameOver:
            return ""
        }
    }

    private func resultStatus(_ game: GinRummyGame, _ result: GinRummyGame.HandResult) -> String {
        if game.phase == .gameOver {
            let doubled = game.isDoubled ? ", then doubled because the other player won no hands" : ""
            return "Totals include 100 for winning the game\(doubled), and 25 for each hand won."
        }
        guard let knocker = result.knocker, let winner = result.winner else {
            return "The stock ran out, so nobody scores."
        }
        if result.isGin { return "\(Self.names[knocker]) went gin: 25 bonus points!" }
        if winner != knocker {
            return "\(Self.names[knocker]) knocked, but \(winner == 0 ? "you" : "Ann") had no more left over: 25 bonus points!"
        }
        return "\(Self.names[knocker]) knocked and won the hand."
    }

    private func resultTitle(_ game: GinRummyGame) -> String {
        guard let winner = game.gameWinner else { return "Hand \(game.handNumber) finished" }
        return winner == GinRummyModel.person ? "You win!" : "Ann wins"
    }

    private func seats(_ game: GinRummyGame) -> [SeatInfo] {
        Self.names.indices.map { seat in
            SeatInfo(id: seat, name: Self.names[seat], score: String(game.finalScores[seat]),
                     detail: detail(game, seat),
                     isTurn: game.result == nil && game.turn == seat)
        }
    }

    private func detail(_ game: GinRummyGame, _ seat: Int) -> String {
        if game.result != nil { return "Hands won: \(game.handsWon[seat])" }
        if seat == GinRummyModel.person { return "\(game.activeHand.deadwoodValue) left over" }
        guard let taken = game.pickedUp[seat].last else { return "\(game.hands[seat].count) cards" }
        return "Took the \(taken.name)"
    }
}
