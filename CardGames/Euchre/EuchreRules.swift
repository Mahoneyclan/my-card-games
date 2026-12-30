// The words on the Rules page for Euchre.

extension EuchreGame {
    static let rules = GameRules(
        aim: "You and Ben play against Ann and Cam. Whichever side chooses trumps tries to win at least three of the five tricks. The first side to \(target) points wins.",
        cards: [
            "There are 32 cards, from aces down to 7s. Everyone gets five, and one more is turned face up.",
            "Trumps beat all other suits. From the top they run: jack of trumps, the other jack of the same colour, ace, king, queen, 10, 9, 8, 7.",
            "The two jacks at the top are called the right and left bowers. The left bower counts as a trump, not as its own suit.",
            "Other suits run from the ace down to the 7."
        ],
        play: [
            "Starting at the dealer's left, each player can accept the turned-up card's suit as trumps, or pass. If someone accepts, the dealer picks up that card and throws one away.",
            "If everyone passes, the card is turned down and each player can name a different suit, or pass. If everyone passes again, the next player deals.",
            "Whoever chooses trumps can play alone. Their partner sits out for that hand.",
            "The player to the dealer's left leads. Play the suit that was led if you can. If you have none, play any card, including a trump.",
            "The highest trump wins the trick. If there are no trumps in it, the highest card of the suit that was led wins. The winner leads next."
        ],
        scoring: [
            "Choose trumps and win three or four tricks: 1 point.",
            "Win all five: 2 points, or 4 if you played alone.",
            "Win fewer than three and you've been euchred: the other side gets 2 points."
        ],
        inThisApp: [
            "To play alone, turn on Play alone before you accept or name trumps.",
            "If you're the dealer and the card is accepted, tap a card to lift it, then tap Discard. After that, tap a card to play it.",
            "The computer players, including Ben, only know what a person in their seat could see.",
            "If the dealer's partner accepts the card and plays alone, the dealer doesn't pick it up, because they're sitting out.",
            "If the player to the dealer's left is sitting out, the next player leads.",
            "Your game is saved as you play."
        ])
}
