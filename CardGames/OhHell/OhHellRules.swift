// The words on the Rules page for Oh Hell.

extension OhHellGame {
    static let rules = GameRules(
        aim: "Win exactly the number of tricks you bid, no more and no fewer. The highest score at the end wins.",
        cards: [
            "All 52 cards are used. Aces are high and twos are low.",
            "There are \(handCount) hands. Everyone gets one card in the first, two in the second, and so on up to \(handCount).",
            "After each deal the next card is turned up, and its suit is trumps. In the last hand every card is dealt, so there are no trumps."
        ],
        play: [
            "Starting with the dealer, each player bids how many tricks they expect to win. You can bid none.",
            "The player to the dealer's left leads the first card. Everyone then plays one card, and the four cards make a trick.",
            "You must play the suit that was led if you can. If you have none, play a trump or any other card.",
            "The highest trump wins the trick. If nobody played a trump, the highest card of the suit that was led wins. The winner leads the next one."
        ],
        scoring: [
            "Win exactly what you bid and you score 1 point for each trick, plus \(bonus).",
            "If you bid none and win none, you score \(bonus).",
            "Win more or fewer than you bid and you score nothing for that hand."
        ],
        inThisApp: [
            "You play against three computer players, each for themselves. They only know what a person in their seat could see.",
            "Tap a number, then Bid. The bids are allowed to add up to the number of tricks in the hand.",
            "While you play, \u{201C}1 of 2\u{201D} beside a name means they've won one trick and bid two.",
            "Tap a card to play it. Cards you can't play now are darker.",
            "There are no bonus points for bidding and winning every trick, or all but one.",
            "If players tie for the highest score, they share the win.",
            "Your game is saved as you play."
        ])
}
