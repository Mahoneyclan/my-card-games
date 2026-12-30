// How the computer bids in Five Hundred, and what it throws away after picking up the widow.

/// Everything one player may know while bidding: never anyone else's hand, nor the widow.
struct FiveHundredBiddingView {
    let seat: Int
    let hand: [Card]
    let calls: [FiveHundredGame.Call]
    let legalBids: [Bid]
}

extension FiveHundredGame {
    var biddingView: FiveHundredBiddingView? {
        guard phase == .bidding, let turn else { return nil }
        return FiveHundredBiddingView(seat: turn, hand: hands[turn], calls: calls, legalBids: legalBids)
    }
}

enum FiveHundredComputerBidder {
    /// The cheapest legal bid in its best suit, or nil to pass.
    static func chooseBid(_ view: FiveHundredBiddingView) -> Bid? {
        let partner = FiveHundredGame.partner(of: view.seat)
        let partnerStrains = Set(view.calls.filter { $0.seat == partner }.compactMap { $0.bid?.strain })
        // Taking the bid from your own partner needs a clearly better hand.
        let isPartnerWinning = view.calls.last { $0.bid != nil }?.seat == partner
        let estimates = Strain.allCases.map { strain in
            let support = partnerStrains.contains(strain) ? 1.0 : 0
            return (strain: strain, tricks: sideTricks(view.hand, strain) + support - (isPartnerWinning ? 1.5 : 0))
        }
        let affordable = estimates.compactMap { estimate -> (bid: Bid, spare: Double)? in
            guard let bid = view.legalBids.first(where: { $0.strain == estimate.strain }) else { return nil }
            let spare = estimate.tricks - Double(bid.tricks)
            return spare >= 0 ? (bid, spare) : nil
        }
        return affordable.max { $0.spare < $1.spare }?.bid
    }

    /// Throws the three cards that leave the strongest hand.
    static func chooseDiscards(_ hand: [Card], _ strain: Strain) -> [Card] {
        var best: (cards: [Card], tricks: Double) = ([], -1)
        for first in hand.indices {
            for second in hand.indices.dropFirst(first + 1) {
                for third in hand.indices.dropFirst(second + 1) {
                    let thrown = [hand[first], hand[second], hand[third]]
                    let tricks = HandStrength.tricks(hand.filter { !thrown.contains($0) }, strain)
                    if tricks > best.tricks { best = (thrown, tricks) }
                }
            }
        }
        return best.cards
    }

    /// Tricks the side should take: this hand's own, plus a usual share from the widow and partner.
    /// The numbers come from playing thousands of computer-only hands. In 800 more, about four bids in five succeeded.
    static func sideTricks(_ hand: [Card], _ strain: Strain) -> Double {
        HandStrength.tricks(hand, strain) * 0.8 + (strain == .noTrumps ? 4 : 3.6)
    }
}
