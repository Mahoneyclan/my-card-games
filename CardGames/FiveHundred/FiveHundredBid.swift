// Bids in Five Hundred and what they are worth (rulebook pages 76–78).

/// Five Hundred plays its tricks by the shared rules for trumps.
typealias FiveHundredTrick = TrumpTrick

struct Bid: Codable, Hashable, Comparable, Sendable {
    let tricks: Int
    let strain: Strain

    /// Every bid from six spades to ten no trumps, lowest first.
    static let all: [Bid] = (6...10).flatMap { tricks in Strain.allCases.map { Bid(tricks: tricks, strain: $0) } }

    /// The book's table: 40 for six spades, 20 more for each step up in suit and 100 more for each trick.
    var value: Int {
        let steps = Strain.allCases.prefix { $0 != strain }.count
        return 40 + (tricks - 6) * 100 + steps * 20
    }

    static func < (lhs: Bid, rhs: Bid) -> Bool { lhs.value < rhs.value }
}
