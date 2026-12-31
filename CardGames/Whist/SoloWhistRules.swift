// The words on the Rules page for Solo Whist.

extension SoloWhistGame {
    static let rules = GameRules(
        aim: "You play for yourself against Ann, Ben and Cam. Bid what you think you can do with your cards, then do it. The highest score after \(handCount) hands wins.",
        cards: [
            "All 52 cards are dealt, so everyone gets \(handSize). Aces are high and twos are low.",
            "The dealer's last card is turned up for everyone to see. Its suit is trumps for some of the bids. The card stays part of the dealer's hand."
        ],
        play: [
            "The player to the dealer's left bids first. Each bid must beat the one before, and the highest bid is played. These are the bids, lowest first."
        ] + SoloBid.allCases.map { "\($0.title): \($0.explanation)" } + [
            "Anyone who hasn't passed can accept a proposal. The player to the dealer's left can still accept one after passing.",
            "If you've been outbid, or nobody accepted your proposal, you can make a higher bid or pass. Anyone else who passes is out of the bidding.",
            "If everyone passes, or nobody accepts a proposal, the cards are thrown in and the next player deals.",
            "The player to the dealer's left leads the first card, except in abondance déclarée, where the bidder leads.",
            "You must play the suit that was led if you can. If you have none, play any card.",
            "The highest trump wins the trick. If nobody played a trump, the highest card of the suit that was led wins. The winner leads the next one."
        ],
        scoring: [
            "A lone bidder who makes their bid collects its points from each of the other three players, or pays each of them if they fail.",
            "In a proposal, each partner collects the points from one opponent, or pays one.",
            "Each trick over or under the bid adds 1 point to every payment, except in the misères and abondance déclarée."
        ],
        inThisApp: [
            "The book doesn't say how long a game is. Here it's \(handCount) hands, and hands that are thrown in don't count. If the top scores are level, it's a tie.",
            "The computer players only know what a person in their seat could see. They never bid abondance déclarée.",
            "Tap a card to play it. Cards you can't play now are darker, so nobody can break the rule about following suit.",
            "A misère stops as soon as the bidder wins a trick, and an abondance déclarée as soon as the bidder loses one.",
            "Whist and Solo Whist each keep their own game, so you can swap between them and carry on later."
        ])
}

extension SoloBid {
    var title: String {
        switch self {
        case .proposal: "Proposal"
        case .solo: "Solo"
        case .misere: "Misère"
        case .abondance: "Abondance"
        case .royalAbondance: "Royal abondance"
        case .misereOuverte: "Misère ouverte"
        case .abondanceDeclaree: "Abondance déclarée"
        }
    }

    /// Its aim in a few words, for the bidding buttons.
    var aim: String {
        switch self {
        case .proposal: "8 tricks with a partner"
        case .solo: "5 tricks alone"
        case .misere: "No tricks, no trumps"
        case .abondance: "9 tricks, you choose trumps"
        case .royalAbondance: "9 tricks, turned-up trumps"
        case .misereOuverte: "No tricks, cards face up"
        case .abondanceDeclaree: "All 13 tricks, no trumps"
        }
    }

    var explanation: String {
        let words = switch self {
        case .proposal: "win \(target) tricks with whoever accepts, using the turned-up suit as trumps"
        case .solo: "win \(target) tricks alone, using the turned-up suit as trumps"
        case .misere: "lose every trick, with no trumps"
        case .abondance: "win \(target) tricks alone, with trumps you choose after the bidding"
        case .royalAbondance: "win \(target) tricks alone, using the turned-up suit as trumps"
        case .misereOuverte: "lose every trick, with no trumps and your cards face up after the first trick"
        case .abondanceDeclaree: "win all \(target) tricks alone, with no trumps"
        }
        return "\(words). \(points) points."
    }
}
