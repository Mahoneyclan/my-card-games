// How the computer plays Gin Rummy. It only ever sees what a person in its seat could see.
import Foundation

/// Everything one player may know on their turn: never the other hand or the stock's order.
struct GinRummyTurnView {
    let hand: [Card]
    let discards: [Card]
    /// Cards the other player openly took and still holds.
    let opponentPickedUp: [Card]
    let stockCount: Int
    let discardable: [Card]
}

extension GinRummyGame {
    var turnView: GinRummyTurnView {
        GinRummyTurnView(hand: hands[turn], discards: discards, opponentPickedUp: pickedUp[1 - turn],
                         stockCount: stock.count, discardable: discardable)
    }
}

enum GinRummyComputerPlayer {
    /// Takes the face-up card only when it completes or extends a meld.
    static func wantsDiscard(_ view: GinRummyTurnView) -> Bool {
        guard let card = view.discards.last else { return false }
        let before = MeldFinder.best(view.hand).deadwoodValue
        let choices = view.hand.map { left in MeldFinder.best((view.hand + [card]).filter { $0 != left }) }
        guard let best = choices.min(by: { $0.deadwoodValue < $1.deadwoodValue }) else { return false }
        return best.deadwoodValue < before && best.melds.contains { $0.contains(card) }
    }

    static func chooseDiscard(_ view: GinRummyTurnView) -> Card? {
        view.discardable.min { cost(of: $0, view) < cost(of: $1, view) }
    }

    /// Knocks early while the other hand is probably still poor; later it wants a lower count, to avoid an undercut.
    static func shouldKnock(deadwood: Int, _ view: GinRummyTurnView) -> Bool {
        if deadwood == 0 || view.stockCount <= GinRummyGame.undrawable { return true }
        return deadwood <= (view.stockCount > 18 ? GinRummyGame.knockLimit : 5)
    }

    /// Low is good to throw: little deadwood left, promising pairs kept, and no help to the other player.
    private static func cost(of card: Card, _ view: GinRummyTurnView) -> Int {
        let layout = MeldFinder.best(view.hand.filter { $0 != card })
        let left = layout.deadwood
        var promising = 0
        for (index, first) in left.enumerated() {
            for second in left.dropFirst(index + 1) where isPromising(first, second) { promising += 1 }
        }
        let helpsOpponent = view.opponentPickedUp.contains { isPromising($0, card) }
        return layout.deadwoodValue * 2 - promising * 5 + (helpsOpponent ? 6 : 0)
    }

    /// Two cards that one more could turn into a meld.
    private static func isPromising(_ a: Card, _ b: Card) -> Bool {
        a.rank == b.rank || (a.suit == b.suit && abs(a.rank.lowOrder - b.rank.lowOrder) <= 2)
    }
}
