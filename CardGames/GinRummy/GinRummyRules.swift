// The words on the Rules page for Gin Rummy.

extension GinRummyGame {
    static let rules = GameRules(
        aim: "Arrange your ten cards into sets, and end the hand with fewer points left over than Ann.",
        cards: [
            "All 52 cards are used and you each get ten. One more is turned face up to start the discards, and the rest are the stock.",
            "A set is three or four cards of one rank, or three or more in a row in one suit.",
            "Aces are low: ace, 2, 3 is a run, but queen, king, ace isn't.",
            "Left over cards count against you: kings, queens and jacks are 10, aces are 1, and the rest are their number."
        ],
        play: [
            "The player who didn't deal may take the first face-up card. If they pass, the dealer may take it. If both pass, the player who didn't deal draws from the stock.",
            "After that, on your turn take the top card of the stock or the discards, then throw one card away.",
            "Knock: after drawing, if your left over cards will add up to \(knockLimit) or less, you can end the hand as you discard.",
            "Go gin: end the hand with every card in a set.",
            "When someone knocks, the other player can add their left over cards to the knocker's sets. They can't after gin.",
            "The last two cards of the stock aren't drawn. If nobody has knocked by then, nobody scores."
        ],
        scoring: [
            "Knock with fewer points left over than the other player and you score the difference.",
            "If the other player has the same or fewer, they score the difference plus \(handBonus).",
            "Go gin and you score all their left over points plus \(handBonus).",
            "The first to \(gameTarget) wins the game and gets \(gameBonus) more. That total doubles if the other player won no hands.",
            "At the end, each player also gets \(handBonus) for every hand they won."
        ],
        inThisApp: [
            "You make your own sets. The app won't point out one you've missed.",
            "Tap cards to lift them, then tap Make set. Your sets sit below your hand.",
            "To add to a set, lift the card and tap the set. To take a card out, tap it in the set with nothing lifted. If the rest no longer make a set, they go back to your hand too.",
            "To throw a card away, lift just that card and tap Discard. Knock or Go gin appears when you can end the hand.",
            "If Ann ends the hand, you can finish your sets before the count. The app then adds your left over cards to hers where they fit.",
            "You can't throw back a card you've just taken from the discards.",
            "The winner of a hand deals the next one.",
            "Your game is saved as you play."
        ])
}
