// How the computer bids and plays in Oh Hell. It only ever sees what a person in its seat could see.
import Foundation

/// Everything one player may know on their turn: never anyone else's hand.
struct OhHellTurnView {
    let hand: [Card]
    let upcard: Card?
    let trick: Trick
    let played: [Card]
    /// Tricks this player still needs to make their bid. Nil while bidding.
    let needed: Int?
    /// True for the player who leads the first card of the hand, or is leading now.
    let isLeader: Bool

    var trumps: Suit? { upcard?.suit }
}

extension OhHellGame {
    var turnView: OhHellTurnView? {
        guard let turn else { return nil }
        return OhHellTurnView(hand: hands[turn], upcard: upcard, trick: trick, played: played,
                              needed: bids[turn].map { $0 - tricksWon[turn] }, isLeader: turn == trick.leader)
    }
}

enum OhHellComputerPlayer {
    static func chooseBid(_ view: OhHellTurnView) -> Int {
        let expected = view.hand.reduce(0) { $0 + Odds(view).worth($1) }
        return min(view.hand.count, Int(expected.rounded()))
    }

    static func chooseCard(_ view: OhHellTurnView) -> Card? {
        let legal = view.trick.legalCards(in: view.hand)
        let odds = Odds(view)
        let chances = legal.map { (card: $0, chance: odds.winChance($0)) }

        // With too many already, the bid is lost, but winning tricks may still spoil someone else's.
        if view.needed != 0 {
            // Last to play, any winner will do, so spend the smallest.
            let certain = chances.filter { $0.chance == 1 }.map(\.card)
            if view.trick.isLastToPlay, let smallest = certain.min(by: { odds.value($0) < odds.value($1) }) { return smallest }
            if let best = chances.max(by: { ($0.chance, odds.value($1.card)) < ($1.chance, odds.value($0.card)) }),
               best.chance > 0.5 || view.trick.cards.isEmpty { return best.card }
            return legal.min { odds.value($0) < odds.value($1) }
        }
        // Avoiding tricks: throw the most dangerous card that is sure to lose.
        let losers = chances.filter { $0.chance == 0 }.map(\.card)
        if let worst = losers.max(by: { odds.value($0) < odds.value($1) }) { return worst }
        // Stuck with the trick: get rid of the highest card. Otherwise hope someone goes over the lowest.
        if view.trick.isLastToPlay { return legal.max { odds.value($0) < odds.value($1) } }
        return chances.min { ($0.chance, odds.value($0.card)) < ($1.chance, odds.value($1.card)) }?.card
    }
}

/// What a player can work out from the cards they haven't seen.
private struct Odds {
    private let view: OhHellTurnView
    private let unseen: [Card]
    /// The chance that one opponent holds any one unseen card.
    private let share: Double

    init(_ view: OhHellTurnView) {
        self.view = view
        unseen = Array(Set(Card.deck).subtracting(view.hand + view.trick.cards + view.played + [view.upcard].compactMap { $0 }))
        share = unseen.isEmpty ? 0 : min(1, Double(view.hand.count) / Double(unseen.count))
    }

    /// Orders cards by how likely they are to win tricks: trumps above everything else.
    func value(_ card: Card) -> Int { card.rank.rawValue + (card.suit == view.trumps ? 20 : 0) }

    /// The chance this card wins the trick on the table: 0 if it's already beaten, 1 if it can't be.
    func winChance(_ card: Card) -> Double {
        var trick = view.trick
        trick.play(card)
        guard trick.winningCard(trumps: view.trumps) == card else { return 0 }
        let opponents = Trick.seatCount - trick.cards.count
        return pow(1 - share * Double(opponents), Double(higher(than: card))) * notTrumped(card, opponents: opponents, round: 0)
    }

    /// Roughly how many tricks this card is worth when bidding.
    func worth(_ card: Card) -> Double {
        let opponents = Trick.seatCount - 1, inPlay = share * Double(opponents), above = higher(than: card)
        let own = view.hand.filter { $0.suit == card.suit }
        // Each smaller card of the suit can be played under one higher card, leaving this one to win later.
        let covers = min(above, own.count { $0.rank < card.rank })
        var chance = 0.0, ways = 1.0
        for held in 0...covers {
            let exactly = ways * pow(inPlay, Double(held)) * pow(1 - inPlay, Double(above - held))
            chance += exactly * pow(Self.coverWorks, Double(held))
            ways *= Double(above - held) / Double(held + 1)
        }
        return chance * getsLed(card) * notTrumped(card, opponents: opponents, round: own.count { $0.rank > card.rank })
    }

    /// How often waiting for a higher card to go actually works. Chosen by playing thousands of games.
    private static let coverWorks = 0.75
    /// How often a trick goes by without a given suit being led. Chosen the same way.
    private static let notLed = 0.75

    /// The chance a card gets to count: in a small hand its suit may never be led, unless you lead it yourself.
    private func getsLed(_ card: Card) -> Double {
        card.suit == view.trumps || view.isLeader ? 1 : 1 - pow(Self.notLed, Double(view.hand.count))
    }

    private func higher(than card: Card) -> Int { unseen.count { $0.suit == card.suit && $0.rank > card.rank } }

    /// The chance no opponent has run out of the suit and can trump it. `round` is how often it has been led before.
    private func notTrumped(_ card: Card, opponents: Int, round: Int) -> Double {
        guard let trumps = view.trumps, card.suit != trumps else { return 1 }
        let left = max(0, unseen.count { $0.suit == card.suit } - round * (Trick.seatCount - 1))
        let isOut = pow(1 - share, Double(left))
        let hasTrump = 1 - pow(1 - share, Double(unseen.count { $0.suit == trumps }))
        return pow(1 - isOut * hasTrump, Double(opponents))
    }
}
