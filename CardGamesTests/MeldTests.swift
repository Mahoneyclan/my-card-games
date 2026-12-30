// Checks groups and runs: finding the best arrangement and laying off (rulebook pages 138–142).
import Testing
@testable import CardGames

struct MeldTests {
    @Test(arguments: [
        ("a group and a run", "4H 4S 4C 9D 10D JD 2C 3H KS QS", 25),
        ("a card that fits two melds goes where it saves most", "7H 7S 7C 8C 9C 10C KH", 10),
        ("ace is low", "AH 2H 3H QS KS", 20),
        ("ace doesn't follow a king", "QH KH AH", 21),
        ("two runs in one suit", "2D 3D 4D 8D 9D 10D", 0),
        ("four of a kind lends one card to a run", "5H 5S 5C 5D 6D 7D", 0)
    ])
    func leastDeadwood(why: String, hand: String, expected: Int) {
        #expect(MeldFinder.best(cards(hand)).deadwoodValue == expected, "\(why)")
    }

    @Test(arguments: [
        ("adds to both ends of a run", "3H 4H 8H KS", ["5H 6H 7H"], 10),
        ("adds the fourth of a rank", "9D 2C", ["9H 9S 9C"], 2),
        ("nothing fits", "9D 2C", ["5H 6H 7H"], 11),
        ("keeps its own meld when that's better", "8H 8S 8C KD", ["5H 6H 7H"], 10)
    ])
    func layingOff(why: String, hand: String, onto: [String], expected: Int) {
        let layout = MeldFinder.best(cards(hand), layingOffOnto: onto.map(cards))
        #expect(layout.deadwoodValue == expected, "\(why)")
        #expect(Set(layout.allCards) == Set(cards(hand)))
    }

    /// Compares against a slower, separate method that tries every possible split of the hand.
    @Test func matchesTryingEverySplit() {
        var generator = SeededGenerator(seed: 9)
        for _ in 0..<40 {
            // Drawn from few ranks and suits, so melds overlap often.
            let pool = Card.deck.filter { $0.rank.lowOrder <= 7 && $0.suit != .spades }
            let hand = Array(pool.shuffled(using: &generator).prefix(9))
            #expect(MeldFinder.best(hand).deadwoodValue == leastBySplitting(hand))
        }
    }

    private func leastBySplitting(_ hand: [Card]) -> Int {
        let subsets = 1 << hand.count
        func pick(_ mask: Int) -> [Card] { hand.indices.filter { mask & (1 << $0) != 0 }.map { hand[$0] } }
        func isMeld(_ cards: [Card]) -> Bool {
            guard cards.count >= 3 else { return false }
            if Set(cards.map(\.rank)).count == 1 { return true }
            let orders = cards.map(\.rank.lowOrder)
            return Set(cards.map(\.suit)).count == 1 && orders.max()! - orders.min()! == cards.count - 1
        }
        let melds = (0..<subsets).filter { isMeld(pick($0)) }
        var least = (0..<subsets).map { pick($0).deadwoodValue }
        for mask in 0..<subsets {
            for meld in melds where mask & meld == meld { least[mask] = min(least[mask], least[mask & ~meld]) }
        }
        return least[subsets - 1]
    }
}
