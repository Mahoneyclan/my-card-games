// Counting points in Cribbage: during the play, and for a hand or the crib. Follows the standard published rules.

/// One reason for points, such as fifteens or a run.
struct CribbagePoints: Codable, Equatable, Sendable {
    /// Raw values are used in saved games, so they must never change.
    enum Reason: String, Codable, Sendable {
        case fifteen, thirtyOne = "thirty-one", pair, threeOfAKind = "three", fourOfAKind = "four", run, flush, nob, heels, last
    }

    let reason: Reason
    let points: Int
}

extension [CribbagePoints] {
    var total: Int { reduce(0) { $0 + $1.points } }
}

extension Rank {
    /// Ace is 1 and court cards are 10.
    var cribbageValue: Int { self == .ace ? 1 : min(rawValue, 10) }
    /// Ace is low, for runs.
    var cribbageOrder: Int { self == .ace ? 1 : rawValue }
}

enum CribbageScore {
    static let limit = 31

    /// Points for the card just played, which is the last one in the round.
    static func play(_ round: [Card]) -> [CribbagePoints] {
        guard let last = round.last else { return [] }
        var points: [CribbagePoints] = []
        let total = round.reduce(0) { $0 + $1.rank.cribbageValue }
        if total == 15 { points.append(.init(reason: .fifteen, points: 2)) }
        if total == limit { points.append(.init(reason: .thirtyOne, points: 2)) }
        if let pairs = sameRank(round.reversed().prefix { $0.rank == last.rank }.count) { points.append(pairs) }
        // The longest run the last few cards make, in any order.
        let run = stride(from: round.count, to: 2, by: -1).first { isRun(round.suffix($0).map(\.rank.cribbageOrder)) }
        if let run { points.append(.init(reason: .run, points: run)) }
        return points
    }

    /// Points for four cards with the starter. The crib needs all five in one suit for a flush.
    static func hand(_ cards: [Card], starter: Card, isCrib: Bool = false) -> [CribbagePoints] {
        let all = cards + [starter]
        var points: [CribbagePoints] = []
        let fifteens = subsets(of: all.map(\.rank.cribbageValue)).count { $0 == 15 }
        points += Array(repeating: .init(reason: .fifteen, points: 2), count: fifteens)
        points += Dictionary(grouping: all, by: \.rank).sorted { $0.key < $1.key }.compactMap { sameRank($0.value.count) }
        points += runs(all.map(\.rank.cribbageOrder))
        if let suit = cards.first?.suit, cards.allSatisfy({ $0.suit == suit }) {
            if starter.suit == suit { points.append(.init(reason: .flush, points: 5)) } else if !isCrib { points.append(.init(reason: .flush, points: 4)) }
        }
        if cards.contains(where: { $0.rank == .jack && $0.suit == starter.suit }) { points.append(.init(reason: .nob, points: 1)) }
        return points
    }

    private static func sameRank(_ count: Int) -> CribbagePoints? {
        switch count {
        case 2: .init(reason: .pair, points: 2)
        case 3: .init(reason: .threeOfAKind, points: 6)
        case 4: .init(reason: .fourOfAKind, points: 12)
        default: nil
        }
    }

    private static func isRun(_ order: [Int]) -> Bool {
        let sorted = order.sorted()
        return zip(sorted, sorted.dropFirst()).allSatisfy { $0 + 1 == $1 }
    }

    /// The longest run, once for each way of making it when a rank is doubled up.
    private static func runs(_ order: [Int]) -> [CribbagePoints] {
        let counts = Dictionary(grouping: order) { $0 }.mapValues(\.count)
        for start in 1...11 where counts[start - 1] == nil && counts[start] != nil {
            var length = 0, ways = 1
            while let count = counts[start + length] {
                ways *= count
                length += 1
            }
            if length >= 3 { return Array(repeating: .init(reason: .run, points: length), count: ways) }
        }
        return []
    }

    /// The total of every choice of these numbers.
    private static func subsets(of values: [Int]) -> [Int] {
        values.reduce([0]) { totals, value in totals + totals.map { $0 + value } }
    }
}
