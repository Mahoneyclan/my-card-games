// The words on the Canasta Rules page.

extension CanastaGame {
    static let rules = GameRules(
        aim: "With your partner, collect sets of cards of one rank. Sets of seven, called canastas, earn the big bonuses. The first side to 5,000 points wins.",
        cards: [
            "Two packs and four jokers are mixed together, 108 cards in all, so you'll see the same card twice. Everyone gets 11.",
            "Jokers and 2s are wild: they can stand for another card.",
            "A set is three or more cards of one rank. It needs at least two cards that aren't wild, and can hold three wild cards at most.",
            "A natural canasta has no wild cards. A mixed canasta has one to three."
        ],
        play: [
            "On your turn, draw a card or take the discards. Then make any sets you can, and discard one card.",
            "Partners share their sets, and either of you can add to them.",
            "Your side's first sets in each hand must reach a minimum number of points: 15 with a score below zero, 50 up to 1,495, 90 up to 2,995, and 120 from 3,000.",
            "To take the discards you must use the top card straight away with two matching cards from your hand. You then get the rest of the pile.",
            "Once your side has sets down, and the pile isn't frozen, one matching card and a wild card will do, or the top card can join a set you already have.",
            "A wild card or red 3 in the pile freezes it: only two matching cards from your hand can take it.",
            "If a wild card is on top, any two matching cards can take it.",
            "A black 3 on top stops the next player taking the pile. Black 3s can only be laid as you go out, and never with wild cards.",
            "Red 3s are bonus cards. They're laid down as soon as they turn up, and replaced from the stock.",
            "Go out by getting rid of every card. Your side needs at least one canasta first."
        ],
        scoring: [
            "Cards in sets: jokers 50, 2s and aces 20, kings down to 8s 10, 7s down to 4s and black 3s 5.",
            "Each natural canasta adds 500 and each mixed canasta 300.",
            "Going out adds 100, or 200 if you hadn't laid any cards in an earlier turn.",
            "Each red 3 adds 100, or 200 each if your side has all four. They count against you if your side laid no sets.",
            "Cards still in your hand and your partner's are taken off your score.",
            "If both sides pass 5,000 together, the higher score wins."
        ],
        inThisApp: [
            "Ben is your partner, against Ann and Cam. The computer players only know what a person in their seat could see.",
            "Tap cards to lift them, then Make set. Tap one of your sets to add the lifted cards to it.",
            "To take the discards, lift the matching cards and tap the pile. If the top card fits a set you already have, just tap the pile.",
            "Sets you've just made are tagged New. Tap one with no cards lifted to take those cards back, until you discard or take the pile.",
            "Finished canastas are filled in: red for natural, black for mixed.",
            "If the stock is empty and the next player can't or doesn't take the discards, the hand ends and is scored.",
            "You don't ask your partner before going out, and Ben won't ask you.",
            "Your game is saved as you play."
        ])
}
