// The words on the Rules page for Pinochle.

extension PinochleGame {
    static let rules = GameRules(
        aim: "Win tricks with valuable cards in them, and claim melds, which are sets of cards worth points. The first to \(firstTarget) points wins.",
        cards: [
            "The pack has \(deck.count) cards: two of every card from nine up to ace.",
            "From high to low they go ace, 10, king, queen, jack, 9. The 10 is second highest.",
            "You and Ann get \(handSize) cards each. The next card is turned up, and its suit is trumps. The rest are the stock."
        ],
        play: [
            "The player who didn't deal leads. The other player answers with one card, and that's a trick.",
            "The highest trump wins, or the highest card of the suit that was led. If the two cards are the same, the first one wins.",
            "While there are cards in the stock you can play anything. You don't have to follow suit.",
            "The winner of each trick may claim one meld. Then both players draw a card, the winner first, and the winner leads again.",
            "Melded cards stay in your hand to play or use again. A card can go into another meld of a different kind, or a better one of the same kind, if you add at least one new card.",
            "The turned-up card is drawn last. After that there are no more melds, and you must follow suit if you can. If a trump is led, you must beat it if you can."
        ],
        scoring: [
            "Trump melds: ace, 10, king, queen and jack of trumps is a sequence, worth 150. The king and queen of trumps are a royal marriage, worth 40.",
            "A king and queen of any other suit are a marriage, worth 20. The queen of spades and jack of diamonds are a pinochle, worth 40.",
            "One of each suit: four aces are worth 100, kings 80, queens 60 and jacks 40.",
            "The 9 of trumps is worth \(ninePoints) when you show it after winning a trick. The first one is swapped for the turned-up card. If the turned-up card is a 9, the dealer scores \(ninePoints) straight away.",
            "Cards in the tricks you win: aces 11, tens 10, kings 4, queens 3 and jacks 2. The last trick is worth \(lastTrickPoints) more. The total is rounded to tens, and only 7, 8 and 9 round up.",
            "If you both reach \(firstTarget) in the same hand, you play on to \(firstTarget + extraTarget), and so on."
        ],
        inThisApp: [
            "Melds you can claim show as buttons after you win a trick. If there's nothing to claim, the cards are drawn for you.",
            "You can show a 9 of trumps and claim a meld in the same turn.",
            "Cards either of you has melded are shown until the stock runs out, because both players have seen them.",
            "After the stock runs out you can play anything if you can't follow suit. The book says some people make you win every trick you can, but this app doesn't.",
            "Ann only knows what a person in her seat could see."
        ])
}

extension PinochleMeld {
    /// Such as "Marriage in hearts".
    var title: String {
        switch kind {
        case .sequence: "Sequence"
        case .royalMarriage: "Royal marriage"
        case .marriage: "Marriage in \(cards.first?.suit?.name ?? "")"
        case .pinochle: "Pinochle"
        case .aces: "Four aces"
        case .kings: "Four kings"
        case .queens: "Four queens"
        case .jacks: "Four jacks"
        }
    }
}
