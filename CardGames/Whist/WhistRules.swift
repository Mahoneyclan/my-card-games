// The words on the Rules page for Whist.

extension WhistGame {
    static let rules = GameRules(
        aim: "You and Ben play against Ann and Cam. Win more tricks than they do. The first side to \(target) points wins a game, and you play the best of three games.",
        cards: [
            "All 52 cards are dealt, so everyone gets \(handSize). Aces are high and twos are low.",
            "The dealer's last card is turned up for everyone to see, and its suit is trumps. The card stays part of the dealer's hand."
        ],
        play: [
            "The player to the dealer's left leads the first card. Everyone then plays one card, and the four cards make a trick.",
            "You must play the suit that was led if you can. If you have none, play a trump or any other card.",
            "The highest trump wins the trick. If nobody played a trump, the highest card of the suit that was led wins. The winner leads the next one."
        ],
        scoring: [
            "A side's first \(book) tricks score nothing. Each one after that scores 1 point.",
            "The ace, king, queen and jack of trumps are called honours. If you and your partner were dealt three of them, your side scores 3 points. All four score 4.",
            "If both sides reach \(target) in the same hand, the side that scored for tricks wins the game.",
            "The winners of a game get a game bonus: 3 points if the losers had none, 2 if they had one or two, and 1 if they had three or four. The losers' honours don't count for this or for the total.",
            "The first side to win \(gamesToWin) games gets a match bonus of \(rubberBonus) points. All the points are then added up, and the higher total wins. The whole match is called a rubber."
        ],
        inThisApp: [
            "The computer players, including Ben, only know what a person in their seat could see.",
            "Tap a card to play it. Cards you can't play now are darker, so nobody can break the rule about following suit.",
            "Honours are counted for you, and shown when the hand is over.",
            "A side can win the most games and still finish with the lower total. If the totals are level, it's a tie.",
            "Your game is saved as you play."
        ])
}
