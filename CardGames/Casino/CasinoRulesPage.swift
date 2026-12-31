// The words on the Rules page for Casino.

extension CasinoGame {
    static let rules = GameRules(
        aim: "Take cards from the table with cards from your hand. Some cards score points, and so does taking the most. The first to \(target) points wins.",
        cards: [
            "You and Ann get \(dealtCount) cards each, and \(dealtCount) go face up on the table. When you've both played yours, you get \(dealtCount) more each until the pack runs out. No more go on the table.",
            "Aces count 1 and the other numbers count themselves. Jacks, queens and kings have no number."
        ],
        play: [
            "The player who didn't deal starts. On each turn, use one card to take, build or leave.",
            "Take: a number card takes any cards of the same number, and any groups that add up to it. A 9 could take a 9, and a 2, 3 and 4, all at once.",
            "A jack, queen or king takes one card that matches it, or all three if they're on the table.",
            "Build: put your card with others on the table to make a number up to \(CasinoRules.highestBuild). You must hold another card of that number, to take the build later.",
            "Either player can take a build with a card of its number, or raise it by adding a card from their hand. You can also put more groups of the same number with it. Once it has two groups, its number can't change.",
            "If you own a build, your next turn must be to take something or build again. You can't just leave a card.",
            "Leave: put your card on the table and take nothing.",
            "At the end, whoever took cards last gets everything still on the table."
        ],
        scoring: [
            "\(mostCards) cards or more: 3 points.",
            "\(mostSpades) spades or more: 1 point.",
            "The 10 of diamonds, called big casino: 2 points.",
            "The 2 of spades, called little casino: 1 point.",
            "Each ace: 1 point.",
            "Each sweep, which is taking everything on the table in one turn: 1 point.",
            "If you both pass \(target) in the same hand, the higher score wins. If you're level, you play another hand."
        ],
        inThisApp: [
            "Tap a card in your hand and the best cards it can take are picked for you. Tap cards on the table to change that, then choose a button.",
            "You can leave a card even when you could take something, unless you own a build.",
            "You always have to keep a card that can take each build you own.",
            "Ann only knows what a person in her seat could see."
        ])
}
