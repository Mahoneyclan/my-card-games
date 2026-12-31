// The Euchre screen. It fills in the shared card table.
import SwiftUI

struct EuchreView: View {
    static let title = "Euchre"
    static let summary = "Choose trumps and win three of five tricks, with Ben as your partner."

    let model: EuchreModel

    var body: some View {
        GameScreen(title: Self.title, rules: EuchreGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game),
                      teams: TeamScores(scores: game.scores, trumps: game.trumps.map(Strain.init)),
                      isPlaying: game.result == nil, notice: notice) {
                bottom(game)
            }
        }
    }

    @ViewBuilder
    private func bottom(_ game: EuchreGame) -> some View {
        let hand = game.hands[EuchreModel.person]
        switch game.phase {
        case .accepting, .naming, .allPassed:
            TrumpChoicePanel(game: game, model: model)
            HandView(cards: hand, playable: Set(hand), tap: model.tap)
        case .dealerDiscard:
            contractLine(game)
            if model.isYourTurn {
                TableButtonRow { Button("Discard", action: model.discard).disabled(model.lifted == nil) }
            }
            HandView(cards: hand, playable: Set(hand), lifted: Set([model.lifted].compactMap { $0 }),
                     drawn: game.dealer == EuchreModel.person ? [game.upcard] : [], tap: model.tap)
        case .playing, .trickComplete:
            contractLine(game)
            HandView(cards: hand, playable: model.playableCards, tap: model.tap)
        case .handOver, .gameOver:
            ResultPanel(title: resultTitle(game), nameHeading: "Side", rows: rows(game),
                        buttonTitle: game.phase == .gameOver ? "New game" : "Next hand",
                        action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        }
    }

    @ViewBuilder
    private func contractLine(_ game: EuchreGame) -> some View {
        if let choice = choiceText(game) {
            ContractLine(contract: choice,
                         tricks: game.phase == .dealerDiscard ? nil : Seats.sideNames.indices.map(game.tricks(forSide:)))
        }
    }

    /// Such as "Ann chose hearts and plays alone".
    private func choiceText(_ game: EuchreGame) -> String? {
        guard let maker = game.maker, let trumps = game.trumps else { return nil }
        let alone = game.isAlone ? (maker == EuchreModel.person ? " and play alone" : " and plays alone") : ""
        return "\(Seats.names[maker]) chose \(trumps.name)\(alone)"
    }

    private func status(_ game: EuchreGame) -> String {
        switch game.phase {
        case .accepting, .naming:
            guard let turn = game.turn, turn != EuchreModel.person else {
                return game.phase == .accepting ? "Your turn: accept \(game.upcard.suit?.name ?? "it") as trumps, or pass"
                    : "Your turn: name trumps, or pass"
            }
            return "\(Seats.names[turn]) is choosing"
        case .allPassed:
            return "Everyone passed twice, so the cards are dealt again"
        case .dealerDiscard:
            return model.isYourTurn ? "You pick up the \(game.upcard.name). Tap a card, then Discard"
                : "\(Seats.names[game.dealer]) picks up the \(game.upcard.name)"
        case .playing:
            guard model.isYourTurn, let table = game.table else { return "\(Seats.names[game.trick.nextSeat]) is playing" }
            return table.prompt(legalCards: game.legalCards)
        case .trickComplete:
            guard let winner = game.table?.winningSeat else { return "" }
            return winner == EuchreModel.person ? "You take the trick" : "\(Seats.names[winner]) takes the trick"
        case .handOver, .gameOver:
            return resultStatus(game)
        }
    }

    private func resultStatus(_ game: EuchreGame) -> String {
        guard let choice = choiceText(game), let maker = game.maker, let result = game.result else { return "" }
        let side = Seats.side(of: maker), won = game.tricks(forSide: side)
        let tricks = "\(won) \(won == 1 ? "trick" : "tricks")"
        return "\(choice). \(Seats.sideNames[side]) " + (result.isMade ? "won \(tricks)." : "were euchred with \(tricks).")
    }

    private func resultTitle(_ game: EuchreGame) -> String {
        guard let side = game.winningSide else { return "Hand \(game.handNumber) finished" }
        return "\(Seats.sideNames[side]) win!"
    }

    private func rows(_ game: EuchreGame) -> [ResultPanel.Row] {
        guard let result = game.result else { return [] }
        return Seats.sideNames.indices.map {
            .init(id: $0, name: Seats.sideNames[$0], thisHand: result.points[$0], total: game.scores[$0])
        }
    }

    private func seats(_ game: EuchreGame) -> [SeatInfo] {
        Seats.names.indices.map { seat in
            SeatInfo(id: seat, name: Seats.names[seat], detail: detail(game, seat), card: game.trick.card(from: seat),
                     isTurn: game.turn == seat, isWinner: game.phase == .trickComplete && game.table?.winningSeat == seat)
        }
    }

    private func detail(_ game: EuchreGame, _ seat: Int) -> String {
        if game.sittingOut == seat { return "Sitting out" }
        if game.maker != nil { return game.tricksWon[seat] == 1 ? "1 trick" : "\(game.tricksWon[seat]) tricks" }
        if game.hasPassed(seat) || game.phase == .allPassed { return "Pass" }
        if seat == game.dealer { return "Dealer" }
        return seat == Seats.partner(of: EuchreModel.person) ? "Partner" : " "
    }
}

/// The turned-up card with Pass and Accept, then the suits to name. It stays in place while others choose.
private struct TrumpChoicePanel: View {
    let game: EuchreGame
    @Bindable var model: EuchreModel

    var body: some View {
        SideBySideStack(spacing: 12) {
            VStack(spacing: 6) {
                Text(game.phase == .accepting ? "Turned up, for \(dealerText)" : "Turned down").font(.caption)
                Group {
                    if game.phase == .accepting { CardView(card: game.upcard) } else { CardBack() }
                }
                .frame(width: 60)
            }
            VStack(spacing: 12) {
                Toggle("Play alone", isOn: $model.isAlone)
                    .fixedSize()
                    .frame(minHeight: 44)
                if game.phase == .accepting {
                    TableButtonRow {
                        Button("Pass", action: model.pass)
                        if let suit = game.upcard.suit {
                            Button("Accept \(suit.name)") { model.choose(suit) }
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        Button("Pass", action: model.pass).buttonStyle(TableButtonStyle())
                        SuitChoices(suits: game.choosableSuits, label: { "Choose \($0.name)" }, choose: model.choose)
                    }
                }
            }
            .disabled(!model.isYourTurn)
        }
    }

    private var dealerText: String {
        game.dealer == EuchreModel.person ? "you as dealer" : "\(Seats.names[game.dealer]) as dealer"
    }
}
