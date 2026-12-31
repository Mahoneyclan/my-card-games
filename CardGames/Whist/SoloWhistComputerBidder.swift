// How the computer bids in Solo Whist. It only ever sees its own cards, the turned-up card and the bids so far.
import Foundation

/// Everything one player may know while bidding: never anyone else's hand.
struct SoloWhistBiddingView {
    let hand: [Card]
    let turnedUp: Suit
    let options: SoloAuction.Options
}

extension SoloWhistGame {
    var biddingView: SoloWhistBiddingView? {
        guard phase == .bidding, let turn, let turnedUp = upcard.suit, let options = auction.options(for: turn) else { return nil }
        return SoloWhistBiddingView(hand: hands[turn], turnedUp: turnedUp, options: options)
    }
}

enum SoloWhistComputerBidder {
    enum Choice: Equatable { case pass, accept, bid(SoloBid) }

    /// The numbers here come from playing thousands of computer-only deals each way.
    private static let toPropose = 3.4
    private static let toAccept = 3.1

    /// Whatever should gain the most, or a pass if everything is likely to lose. Never abondance déclarée, which needs
    /// a hand hardly anyone is ever dealt.
    static func choose(_ view: SoloWhistBiddingView) -> Choice {
        let strength = strength(view.hand, trumps: view.turnedUp)
        let best = view.options.bids.map { (bid: $0, gain: expectedGain($0, view, strength: strength)) }.max { $0.gain < $1.gain }
        if let best, best.gain > 0 { return .bid(best.bid) }
        if view.options.canAccept, strength >= toAccept { return .accept }
        return view.options.bids.contains(.proposal) && strength >= toPropose ? .bid(.proposal) : .pass
    }

    /// The suit to name in abondance.
    static func chooseTrumps(_ hand: [Card]) -> Suit {
        Suit.allCases.max { strength(hand, trumps: $0) < strength(hand, trumps: $1) } ?? .spades
    }

    /// Points from each opponent, on average. Zero for the bids decided another way.
    private static func expectedGain(_ bid: SoloBid, _ view: SoloWhistBiddingView, strength: Double) -> Double {
        switch bid {
        case .proposal, .abondanceDeclaree: return 0
        case .solo: return gain(bid, tricks: strength, evenAt: 4.5)
        case .royalAbondance: return gain(bid, tricks: strength, evenAt: 7.95)
        case .abondance: return gain(bid, tricks: Self.strength(view.hand, trumps: chooseTrumps(view.hand)), evenAt: 7.95)
        case .misere: return misereDanger(view.hand) <= 1 ? 4 : 0
        case .misereOuverte: return misereDanger(view.hand) == 0 ? 10 : 0
        }
    }

    /// `evenAt` is the strength that makes the bid half the time.
    private static func gain(_ bid: SoloBid, tricks: Double, evenAt: Double) -> Double {
        let chance = 1 / (1 + exp((evenAt - tricks) * 2))
        return Double(bid.points) * (2 * chance - 1) + tricks - evenAt
    }

    /// Roughly how many tricks a hand wins alone against three.
    static func strength(_ hand: [Card], trumps: Suit) -> Double {
        let own = hand.filter { $0.suit == trumps }
        var tricks = -1.4 + 0.55 * Double(own.count) + 0.2 * Double(max(0, own.count - 4))
        for card in own { tricks += trumpHonours[card.rank] ?? 0 }
        for suit in Suit.allCases where suit != trumps {
            let ranks = hand.filter { $0.suit == suit }.map(\.rank)
            if ranks.contains(.ace) { tricks += 1.1 }
            if ranks.contains(.king), ranks.count >= 2 { tricks += 0.7 }
            if ranks.contains(.queen), ranks.count >= 3 { tricks += 0.3 }
            // Short suits can be trumped.
            if own.count >= 3, ranks.count < 2 { tricks += ranks.isEmpty ? 0.95 : 0.5 }
            if ranks.count == 2 { tricks += 0.15 }
        }
        return tricks
    }

    private static let trumpHonours: [Rank: Double] = [.ace: 0.9, .king: 0.9, .queen: 0.65, .jack: 0.45, .ten: 0.25]

    /// Zero or one gives a misère a better than even chance.
    private static func misereDanger(_ hand: [Card]) -> Int {
        let unseen = Card.deck.filter { !hand.contains($0) }
        return Suit.allCases.reduce(0) { $0 + max(0, SoloWhistComputerPlayer.danger($1, in: hand, unseen: unseen) - 2) }
    }
}
