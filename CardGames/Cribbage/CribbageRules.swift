// The words on the Rules page for Cribbage.

extension CribbageGame {
    static let rules = GameRules(
        aim: "Score points with your cards as you play them, and again when the hands are counted. The first to \(target) points wins.",
        cards: [
            "You and Ann get \(dealtCount) cards each from an ordinary pack. The deal swaps every hand.",
            "Aces are low and count 1. Jacks, queens and kings count 10. The rest count their number."
        ],
        play: [
            "First put two of your cards aside. Everyone's go into the crib, an extra hand that belongs to the dealer.",
            "A card called the starter is then turned up. If it's a jack, the dealer scores 2.",
            "The player who didn't deal plays the first card. Take turns to play a card and add its value to the count, which can't go past \(CribbageScore.limit).",
            "If you can't play without going past \(CribbageScore.limit), you miss out and the other player carries on while they can. That's called a go.",
            "When nobody can play, the count goes back to nothing. Whoever didn't play the last card leads, if they have cards left.",
            "When all the cards are played, both hands are counted, then the crib. The starter counts as part of each one."
        ],
        scoring: [
            "During the play: 2 points for making the count 15, 2 for making it \(CribbageScore.limit), or 1 for the last card before it goes back to nothing.",
            "Also during the play: 2 for matching the rank of the card before, 6 for a third in a row and 12 for a fourth. A run of three or more cards scores 1 for each card, in any order, as long as nothing else comes between them.",
            "Counting a hand: 2 for each group of cards that adds up to 15, 2 for each pair, and 1 for each card in a run of three or more.",
            "Four cards of one suit in your hand score 4, or 5 if the starter matches too. The crib needs all five.",
            "The jack of the same suit as the starter scores 1.",
            "The hand of the player who didn't deal is counted first, then the dealer's hand, then the crib. The game stops as soon as somebody reaches \(target)."
        ],
        inThisApp: [
            "This game isn't in the rulebook the others come from, so it follows the usual rules for two players.",
            "Tap two cards, then the crib button. After that, tap a card to play it. Cards that would take the count past \(CribbageScore.limit) are darker.",
            "Points are counted for you, and a go is called for you when you can't play.",
            "Ann never sees your cards or what you put in the crib.",
            "There's no extra win for beating somebody by a long way."
        ])
}
