// The Solo Whist screen. It fills in the shared card table.
import SwiftUI

struct SoloWhistView<Footer: View>: View {
    let model: SoloWhistModel
    /// Below your cards, so they never move.
    @ViewBuilder let footer: Footer

    var body: some View {
        GameScreen(title: WhistVersion.solo.title, rules: SoloWhistGame.rules, session: model.session) { game, notice in
            // The empty table makes way for the bids, so your whole hand can be seen with them.
            CardTable(status: status(game), seats: seats(game), isPlaying: game.contract != nil && game.result == nil, notice: notice,
                      heading: game.result == nil ? heading(game) : nil) {
                bottom(game)
                footer
            }
        }
    }

    @ViewBuilder
    private func bottom(_ game: SoloWhistGame) -> some View {
        let hand = game.hands[SoloWhistModel.person]
        switch game.phase {
        case .bidding, .allPassed:
            // Stays in place while others bid, so your hand doesn't move.
            SoloBidPanel(options: model.options, call: model.call, accept: model.accept)
                .id("\(model.session.newGames) \(game.dealer) \(game.auction.calls.count)") // Fresh choices each turn.
            HandView(cards: hand, playable: Set(hand), tap: model.play)
        case .choosingTrumps:
            if model.isYourTurn {
                SuitChoices(suits: Suit.allCases, label: { "Trumps are \($0.name)" }, choose: model.nameTrumps)
            }
            HandView(cards: hand, playable: Set(hand), tap: model.play)
        case .playing, .trickComplete:
            if let seat = game.faceUpSeat, seat != SoloWhistModel.person {
                FaceUpHand(owner: Seats.names[seat], cards: game.hands[seat])
            }
            HandView(cards: hand, playable: model.playableCards, tap: model.play)
        case .handOver, .gameOver:
            ResultPanel(title: game.phase == .gameOver ? Seats.winnerText(game.winners) : "Hand \(game.handNumber) of \(SoloWhistGame.handCount) finished",
                        rows: rows(game), buttonTitle: game.phase == .gameOver ? "New game" : "Next hand",
                        action: game.phase == .gameOver ? model.session.newGame : model.nextHand)
        }
    }

    /// The turned-up card, what's being played, and how far through the game this is.
    private func heading(_ game: SoloWhistGame) -> HandHeading {
        var lines = ["Hand \(game.handNumber) of \(SoloWhistGame.handCount)"]
        guard let contract = game.contract else {
            return HandHeading(card: game.upcard, title: "\(Seats.names[game.dealer]) dealt and turned up \(game.upcard.suit?.name ?? "trumps")", lines: lines)
        }
        if let trumps = game.trumps {
            lines.insert("\(progress(game, contract)). \(trumps == .noTrumps ? "No trumps" : "Trumps are \(trumps.name)")", at: 0)
        }
        return HandHeading(card: game.upcard, title: "\(bidders(contract)): \(contract.bid.title)", lines: lines)
    }

    private func bidders(_ contract: SoloAuction.Contract) -> String {
        contract.bidders.sorted().map { Seats.names[$0] }.formatted(.list(type: .and))
    }

    private func progress(_ game: SoloWhistGame, _ contract: SoloAuction.Contract) -> String {
        contract.bid.isMisere ? "No tricks allowed" : "\(game.biddersTricks) of \(contract.bid.target) tricks"
    }

    private func status(_ game: SoloWhistGame) -> String {
        switch game.phase {
        case .bidding:
            guard let turn = game.turn, turn != SoloWhistModel.person else {
                return model.options?.canAccept == true ? "Your turn: bid, accept or pass" : "Your turn: bid or pass"
            }
            return "\(Seats.names[turn]) is bidding"
        case .allPassed:
            let isProposed = game.auction.calls.contains { $0.bid != nil }
            return isProposed ? "Nobody accepted the proposal, so the cards are dealt again" : "Everyone passed, so the cards are dealt again"
        case .choosingTrumps:
            return model.isYourTurn ? "Your turn: choose trumps" : "\(Seats.names[game.turn ?? 0]) is choosing trumps"
        case .playing:
            guard model.isYourTurn else { return "\(Seats.names[game.trick.nextSeat]) is playing" }
            return game.trick.prompt(legalCards: game.legalCards)
        case .trickComplete:
            guard let winner = game.table?.winningSeat else { return "" }
            return winner == SoloWhistModel.person ? "You take the trick" : "\(Seats.names[winner]) takes the trick"
        case .handOver, .gameOver:
            guard let contract = game.contract, let result = game.result else { return "" }
            let tricks = game.biddersTricks == 1 ? "1 trick" : "\(game.biddersTricks) tricks"
            return "\(bidders(contract)) \(result.isMade ? "made" : "failed") \(contract.bid.title) with \(tricks)"
        }
    }

    private func seats(_ game: SoloWhistGame) -> [SeatInfo] {
        Seats.names.indices.map { seat in
            SeatInfo(id: seat, name: Seats.names[seat], score: String(game.scores[seat]), detail: detail(game, seat),
                     card: game.trick.card(from: seat), isTurn: game.turn == seat,
                     isWinner: game.phase == .trickComplete && game.table?.winningSeat == seat)
        }
    }

    private func detail(_ game: SoloWhistGame, _ seat: Int) -> String {
        if game.contract != nil { return game.tricksWon[seat] == 1 ? "1 trick" : "\(game.tricksWon[seat]) tricks" }
        guard let call = game.auction.calls.last(where: { $0.seat == seat }) else { return seat == game.dealer ? "Dealer" : " " }
        return call.isAcceptance ? "Accepts" : call.bid?.title ?? "Pass"
    }

    private func rows(_ game: SoloWhistGame) -> [ResultPanel.Row] {
        guard let result = game.result else { return [] }
        return Seats.names.indices.map {
            .init(id: $0, name: Seats.names[$0], thisHand: result.points[$0], total: game.scores[$0])
        }
    }
}

/// The seven bids with what each one means, then what to do. Bids you can't make now are faded.
private struct SoloBidPanel: View {
    /// Nil while others bid.
    let options: SoloAuction.Options?
    let call: (SoloBid?) -> Void
    let accept: () -> Void
    @State private var chosen: SoloBid?
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: isSideBySide ? 4 : 6) {
                ForEach(SoloBid.allCases, id: \.self) { bid in
                    Button { chosen = bid } label: {
                        VStack(spacing: 0) {
                            Text(bid.title).font(.subheadline.bold())
                            Text(bid.aim).font(.caption)
                        }
                        .padding(4)
                    }
                    .buttonStyle(ChoiceStyle(isChosen: chosen == bid))
                    .disabled(options?.bids.contains(bid) != true)
                    .accessibilityLabel("\(bid.title): \(bid.aim), \(bid.points) points")
                }
                // On a sideways phone these fill the last row, so your whole hand can be seen.
                if isSideBySide {
                    HStack(spacing: 6) { passButtons }.buttonStyle(ChoiceStyle(isChosen: false)).disabled(options == nil)
                    bidButton("Bid").buttonStyle(ChoiceStyle(isChosen: false)).disabled(options == nil)
                }
            }
            if !isSideBySide {
                TableButtonRow {
                    passButtons
                    bidButton(chosen.map { "Bid \($0.title)" } ?? "Bid")
                }
                .disabled(options == nil)
            }
        }
        .frame(maxWidth: 420)
    }

    @ViewBuilder private var passButtons: some View {
        Button("Pass") { call(nil) }
        if options?.canAccept == true { Button("Accept", action: accept) }
    }

    private func bidButton(_ title: String) -> some View {
        Button(title) { if let chosen { call(chosen) } }
            .disabled(chosen == nil)
            .accessibilityLabel(chosen.map { "Bid \($0.title)" } ?? "Bid")
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: textSize.isAccessibilitySize ? 1 : isSideBySide ? 3 : 2)
    }
}

/// The bidder's cards in misère ouverte, which everyone may see.
private struct FaceUpHand: View {
    let owner: String
    let cards: [Card]

    var body: some View {
        VStack(spacing: 6) {
            Text("\(owner)'s cards").font(.caption)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 36, maximum: 46), spacing: 4)], spacing: 4) {
                ForEach(cards, id: \.self) { CardView(card: $0) }
            }
            .frame(maxWidth: 420)
        }
    }
}
