// A rough count of the tricks a hand should win by itself with given trumps. Shared by Five Hundred and Euchre.

enum HandStrength {
    static func tricks(_ hand: [Card], _ strain: Strain) -> Double {
        let sides = Suit.allCases.filter { $0 != strain.suit }.map { suit in
            hand.filter { strain.suit(of: $0) == suit }.map(\.rank).sorted(by: >)
        }
        guard let trumpSuit = strain.suit else {
            return (hand.contains(.joker) ? 1 : 0) + sides.reduce(0) { $0 + noTrumpTricks($1) }
        }
        let trumps = hand.filter { strain.suit(of: $0) == trumpSuit }.map(strain.strength).sorted(by: >)
        let trumpTricks = trumps.enumerated().reduce(0.0) { sum, trump in
            // From the fourth trump on, the others have usually run out.
            sum + max(trumpValue(trump.element), trump.offset >= 3 ? 0.8 : 0)
        }
        return trumpTricks + sides.reduce(0) { $0 + sideSuitTricks($1, trumps: trumps.count) }
    }

    static func trumpValue(_ strength: Int) -> Double {
        switch strength {
        case 20...: 1 // Joker and right bower.
        case 19: 0.9
        case Rank.ace.rawValue: 0.7
        case Rank.king.rawValue: 0.55
        case Rank.queen.rawValue: 0.45
        default: 0.3
        }
    }

    private static func sideSuitTricks(_ ranks: [Rank], trumps: Int) -> Double {
        var tricks = 0.0
        if ranks.first == .ace { tricks += 0.85 }
        if ranks.count >= 2, ranks.contains(.king) { tricks += ranks.first == .ace ? 0.6 : 0.35 }
        // Short suits let a hand with spare trumps win by trumping.
        if trumps >= 3, ranks.count < 2 { tricks += ranks.isEmpty ? 0.6 : 0.3 }
        return tricks
    }

    private static func noTrumpTricks(_ ranks: [Rank]) -> Double {
        var tricks = 0.0
        if ranks.first == .ace { tricks += 0.95 }
        if ranks.count >= 2, ranks.contains(.king) { tricks += ranks.first == .ace ? 0.85 : 0.5 }
        if ranks.count >= 3, ranks.contains(.queen) { tricks += ranks.first == .ace ? 0.6 : 0.3 }
        if ranks.first == .ace { tricks += Double(max(0, ranks.count - 4)) * 0.6 }
        return tricks
    }
}
