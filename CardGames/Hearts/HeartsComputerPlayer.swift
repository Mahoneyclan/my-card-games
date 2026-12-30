// How the computer chooses a card in Hearts. It only ever sees what a person in its seat could see.
import Foundation

/// Everything one player may know on their turn: never anyone else's hand.
struct HeartsTurnView {
    let variant: HeartsVariant
    let hand: [Card]
    let trick: Trick
    let collected: [Card]
    /// Points taken so far by each seat, which everyone at the table can see.
    var handPenalties = [0, 0, 0, 0]

    /// Another player who alone has taken points, and enough of them to be going for the lot.
    var likelySweeper: Int? {
        let takers = handPenalties.indices.filter { handPenalties[$0] > 0 }
        guard takers.count == 1, let taker = takers.first,
              taker != trick.nextSeat, handPenalties[taker] >= 6 else { return nil }
        return taker
    }
}

extension HeartsGame {
    var turnView: HeartsTurnView? {
        guard let turn else { return nil }
        return HeartsTurnView(variant: variant, hand: hands[turn], trick: trick, collected: collected,
                              handPenalties: handPenalties)
    }
}

enum HeartsComputerPlayer {
    static func chooseCard(_ view: HeartsTurnView) -> Card? {
        guard let winning = view.trick.winningCard else {
            return view.hand.min { leadRisk($0, view) < leadRisk($1, view) }
        }
        let legal = view.trick.legalCards(in: view.hand)
        if let sweeper = view.likelySweeper, sweeper == view.trick.winningSeat,
           let blocking = block(legal, beating: winning, view) { return blocking }
        guard legal.first?.suit == winning.suit else {
            return legal.max { discardValue($0, view) < discardValue($1, view) }
        }
        return follow(legal, beating: winning, view)
    }

    /// Stops one player taking every penalty card: win a trick with a few points in it, or at least add none.
    private static func block(_ legal: [Card], beating winning: Card, _ view: HeartsTurnView) -> Card? {
        func penalty(_ card: Card) -> Int { view.variant.penalty(for: card) }
        let trickPoints = view.trick.cards.reduce(0) { $0 + penalty($1) }
        let winners = legal.filter { $0.suit == winning.suit && $0.rank > winning.rank && penalty($0) <= 1 }
        if (1..<13).contains(trickPoints), let highest = winners.max(by: { $0.rank < $1.rank }) { return highest }
        // Only step in here if the usual choice would hand over points.
        guard legal.contains(where: { penalty($0) > 0 }) else { return nil }
        return legal.filter { penalty($0) == 0 }.max { $0.rank < $1.rank }
    }

    private static func follow(_ legal: [Card], beating winning: Card, _ view: HeartsTurnView) -> Card? {
        func penalty(_ card: Card) -> Int { view.variant.penalty(for: card) }
        let losing = legal.filter { $0.rank < winning.rank }
        let bestLosing = losing.max { (penalty($0), $0.rank) < (penalty($1), $1.rank) }
        let isLast = view.trick.isLastToPlay

        // Someone else is taking this trick: hand them a penalty card.
        if let bestLosing, penalty(bestLosing) > 0 { return bestLosing }
        // Last to play and the trick is harmless: a free chance to get rid of a high card.
        if isLast, view.trick.cards.allSatisfy({ penalty($0) == 0 }),
           let highest = legal.filter({ penalty($0) == 0 }).max(by: { $0.rank < $1.rank }) {
            return highest
        }
        if let bestLosing { return bestLosing }
        // Forced above the winning card. If last, the trick is ours anyway, so spend the highest.
        return legal.min { a, b in
            if penalty(a) != penalty(b) { return penalty(a) < penalty(b) }
            return isLast ? a.rank > b.rank : a.rank < b.rank
        }
    }

    /// The share of unseen cards in the suit that this card would beat: low means safe to lead.
    private static func leadRisk(_ card: Card, _ view: HeartsTurnView) -> Double {
        let unseen = unseenCards(view).filter { $0.suit == card.suit }
        let lower = unseen.count { $0.rank < card.rank }
        let ownPenalty = view.variant.penalty(for: card) > 1 ? 1.0 : 0
        return Double(lower + 1) / Double(unseen.count + 1) + ownPenalty
    }

    /// How much the computer wants to be rid of a card when it can't follow suit.
    private static func discardValue(_ card: Card, _ view: HeartsTurnView) -> Int {
        let penalty = view.variant.penalty(for: card)
        if penalty > 1 { return 300 }
        let lady = HeartsVariant.blackLadyCard
        if view.variant == .blackLady, card.suit == lady.suit, card.rank > lady.rank,
           unseenCards(view).contains(lady) {
            return 200 + card.rank.rawValue // Could be forced to capture the queen of spades.
        }
        return (penalty > 0 ? 100 : 0) + card.rank.rawValue
    }

    private static func unseenCards(_ view: HeartsTurnView) -> Set<Card> {
        Set(Card.deck).subtracting(view.hand + view.trick.cards + view.collected)
    }
}
