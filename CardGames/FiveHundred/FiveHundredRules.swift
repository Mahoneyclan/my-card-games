// The words on the Rules page for Five Hundred.

extension FiveHundredGame {
    static let rules = GameRules(
        aim: "You and Ben play against Ann and Cam. Bid for how many of the ten tricks your side will win, then win them. The first side to \(target) wins.",
        cards: [
            "There are 43 cards: aces down to fives, the 4 of hearts, the 4 of spades and the joker. Everyone gets ten, and three go face down in the widow.",
            "Trumps beat all other suits. From the top they run: joker, jack of trumps, the other jack of the same colour, ace, king, queen, 10 and down.",
            "The two jacks at the top are called the right and left bowers. The left bower counts as a trump, not as its own suit.",
            "Other suits run from the ace down. With no trumps, the jacks are ordinary cards and the joker is the only card that beats every suit."
        ],
        play: [
            "Bidding starts at the dealer's left. Bid how many tricks your side will win, from 6 to 10, and which suit will be trumps. Each bid must be higher than the last.",
            "Suits rank spades, clubs, diamonds, hearts, then no trumps. Once you pass, you can't bid again in that hand.",
            "The highest bidder picks up the widow, throws away any three cards, and leads to the first trick.",
            "Play the suit that was led if you can. If you have none, play any card, including a trump.",
            "The highest trump wins the trick. If there are no trumps in it, the highest card of the suit that was led wins. The winner leads next.",
            "With no trumps, the joker can be played to any trick and wins it. If you lead it, you name the suit everyone must follow. It can't be a suit you've already shown you've run out of."
        ],
        scoring: [
            "A bid of six spades is worth 40. Each step up in suit adds 20, and each extra trick adds 100, so seven hearts is worth 200 and ten no trumps is worth 520.",
            "Win at least as many tricks as you bid and your side scores its value. Fall short and you lose that amount, so scores can go below zero.",
            "Extra tricks score nothing, but winning all ten scores at least \(slamPoints).",
            "The other side always scores \(pointsPerTrick) for each trick it wins.",
            "If both sides reach \(target) on the same hand, the side that bid wins."
        ],
        inThisApp: [
            "To bid, tap a number, tap a suit, then tap Bid.",
            "If you win the bid, tap three cards to lift them, then tap Discard. After that, tap a card to play it.",
            "The computer players, including Ben, only know what a person in their seat could see.",
            "The widow is shown to everyone once the bid is won.",
            "If everyone passes, the cards are dealt again by the next player.",
            "There is no misère (bidding to lose every trick).",
            "You can reach \(target) on the \(pointsPerTrick) points for each trick. You don't have to win on a bid.",
            "Your game is saved as you play."
        ])
}
