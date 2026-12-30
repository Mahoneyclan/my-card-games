// The Five Hundred screen. It fills in the shared card table.
import SwiftUI

struct FiveHundredView: View {
    static let title = "Five Hundred"
    static let summary = "Bid for trumps with Ben as your partner. First side to 500 wins."

    let model: FiveHundredModel

    var body: some View {
        GameScreen(title: Self.title, rules: FiveHundredGame.rules, session: model.session) { game, notice in
            CardTable(status: status(game), seats: seats(game),
                      teams: TeamScores(scores: game.scores, trumps: game.contract?.strain),
                      isPlaying: game.result == nil, notice: notice) {
                bottom(game)
            }
        }
    }

    @ViewBuilder
    private func bottom(_ game: FiveHundredGame) -> some View {
        let hand = game.hands[FiveHundredModel.person]
        switch game.phase {
        case .bidding, .allPassed:
            // Stays in place while others bid, so your hand doesn't move.
            BidPanel(legalBids: model.isYourTurn ? game.legalBids : [], call: model.call)
                .id(game.calls.count) // Fresh choices each turn.
                .disabled(!model.isYourTurn)
            HandView(cards: hand, playable: Set(hand), tap: model.tap)
        case .widow:
            contractLine(game)
            if model.isYourTurn {
                TableButtonRow { Button("Discard", action: model.discard).disabled(!model.canDiscard) }
            } else {
                WidowView(cards: game.widow)
            }
            // The winner's hand already holds the widow, so it's tagged there instead of being shown twice.
            HandView(cards: hand, playable: Set(hand), lifted: model.lifted,
                     drawn: model.isYourTurn ? Set(game.widow) : [], tap: model.tap)
        case .playing, .trickComplete:
            contractLine(game)
            if model.isNamingJoker {
                SuitChoices(suits: game.jokerSuits, label: { "Joker as \($0.name)" }, choose: model.leadJoker)
            }
            HandView(cards: hand, playable: model.playableCards, lifted: model.isNamingJoker ? [.joker] : [], tap: model.tap)
        case .handOver, .gameOver:
            ResultPanel(title: resultTitle(game), nameHeading: "Side", rows: rows(game),
                        buttonTitle: game.phase == .gameOver ? "New game" : "Next hand",
                        action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        }
    }

    @ViewBuilder
    private func contractLine(_ game: FiveHundredGame) -> some View {
        if let bidder = game.bidder, let contract = game.contract {
            ContractLine(contract: "\(Seats.names[bidder]) bid \(contract.name)",
                         tricks: game.phase == .widow ? nil : Seats.sideNames.indices.map(game.tricks(forSide:)))
        }
    }

    private func status(_ game: FiveHundredGame) -> String {
        switch game.phase {
        case .bidding:
            guard let turn = game.turn, turn != FiveHundredModel.person else { return "Your turn: bid or pass" }
            return "\(Seats.names[turn]) is bidding"
        case .allPassed:
            return "Everyone passed, so the cards are dealt again"
        case .widow:
            guard let bidder = game.bidder, bidder != FiveHundredModel.person else {
                return "You won the bid and picked up three new cards. Discard any three"
            }
            return "\(Seats.names[bidder]) won the bid and takes the widow"
        case .playing:
            return playingStatus(game)
        case .trickComplete:
            guard let winner = game.table?.winningSeat else { return "" }
            return winner == FiveHundredModel.person ? "You take the trick" : "\(Seats.names[winner]) takes the trick"
        case .handOver, .gameOver:
            return resultStatus(game)
        }
    }

    private func playingStatus(_ game: FiveHundredGame) -> String {
        guard model.isYourTurn, let table = game.table else { return "\(Seats.names[game.trick.nextSeat]) is playing" }
        if model.isNamingJoker { return "Which suit is the joker?" }
        return table.prompt(legalCards: game.legalCards)
    }

    private func resultStatus(_ game: FiveHundredGame) -> String {
        guard let bidder = game.bidder, let contract = game.contract, let result = game.result else { return "" }
        let side = FiveHundredGame.side(of: bidder)
        let outcome = result.isMade ? "made it" : "fell short"
        return "\(Seats.names[bidder]) bid \(contract.name). \(Seats.sideNames[side]) \(outcome) with \(game.tricks(forSide: side))."
    }

    private func resultTitle(_ game: FiveHundredGame) -> String {
        guard let side = game.winningSide else { return "Hand \(game.handNumber) finished" }
        return "\(Seats.sideNames[side]) win!"
    }

    private func rows(_ game: FiveHundredGame) -> [ResultPanel.Row] {
        guard let result = game.result else { return [] }
        return Seats.sideNames.indices.map {
            .init(id: $0, name: Seats.sideNames[$0], thisHand: result.points[$0], total: game.scores[$0])
        }
    }

    private func seats(_ game: FiveHundredGame) -> [SeatInfo] {
        Seats.names.indices.map { seat in
            SeatInfo(id: seat, name: Seats.names[seat], detail: detail(game, seat), card: game.trick.card(from: seat),
                     isTurn: game.turn == seat, isWinner: game.phase == .trickComplete && game.table?.winningSeat == seat)
        }
    }

    private func detail(_ game: FiveHundredGame, _ seat: Int) -> String {
        if game.contract != nil { return game.tricksWon[seat] == 1 ? "1 trick" : "\(game.tricksWon[seat]) tricks" }
        guard let call = game.calls.last(where: { $0.seat == seat }) else {
            return seat == FiveHundredGame.partner(of: FiveHundredModel.person) ? "Partner" : " "
        }
        return call.bid?.shortName ?? "Pass"
    }
}

/// The three extra cards another player picked up, which everyone may see.
private struct WidowView: View {
    let cards: [Card]

    var body: some View {
        VStack(spacing: 6) {
            Text("The widow").font(.caption)
            HStack(spacing: 6) {
                ForEach(cards, id: \.self) { CardView(card: $0).frame(width: 46) }
            }
        }
    }
}
