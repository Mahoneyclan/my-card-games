// The words on the Rules page for Hearts and Black Lady.

extension HeartsVariant {
    var rules: GameRules {
        let isBlackLady = self == .blackLady
        return GameRules(
            aim: isBlackLady
                ? "Finish with the lowest score by not winning tricks that contain hearts or the queen of spades."
                : "Finish with the lowest score by not winning tricks that contain hearts.",
            cards: [
                "All 52 cards are used and each player gets 13.",
                "Aces are high and twos are low. There are no trumps."
            ],
            play: [
                "The player to the dealer's left leads the first card. Everyone then plays one card, and the four cards make a trick.",
                "You must play the suit that was led if you can. If you have none, play any card.",
                "The highest card of the suit that was led wins the trick, and the winner leads the next one."
            ],
            scoring: [
                "Each heart in the tricks you win costs you 1 point.",
                isBlackLady ? "The queen of spades costs 13 points." : nil,
                "Take every \(isBlackLady ? "heart and the queen of spades" : "heart") and you score 0, while everyone else scores \(pointsPerHand).",
                "The game ends when someone reaches \(HeartsGame.targetScore). The lowest score wins."
            ].compactMap { $0 },
            inThisApp: [
                "You play against three computer players. They only know what a person in their seat could see.",
                "Tap a card to play it. Cards you can't play now are darker.",
                "The hand stops once every \(isBlackLady ? "heart and the queen of spades have" : "heart has") been played, because nothing else can score.",
                "If players tie for the lowest score, they share the win.",
                isBlackLady ? "For Hearts without the queen of spades, tap Hearts under your cards."
                    : "For Black Lady, where the queen of spades costs 13 points, tap Black Lady under your cards.",
                "Your game is saved as you play."
            ])
    }
}
