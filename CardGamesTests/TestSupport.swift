// Helpers for the tests: short card names, repeatable shuffles and a stand-in for saving.
import Foundation
@testable import CardGames

/// Reads "QS 10H AC" as cards. A typo in a test stops that test run.
func cards(_ text: String) -> [Card] {
    let suits: [Character: Suit] = ["C": .clubs, "D": .diamonds, "S": .spades, "H": .hearts]
    return text.split(separator: " ").map { word in
        if word == "Joker" { return .joker }
        let rank = Rank.allCases.first { $0.label == word.dropLast() }
        guard let rank, let suit = word.last.flatMap({ suits[$0] }) else { fatalError("Bad card: \(word)") }
        return Card(rank: rank, suit: suit)
    }
}

/// SplitMix64: the same seed always gives the same shuffles.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Stands in for the disk.
actor FakeStorage: GameStorage {
    struct Problem: Error {}
    private(set) var saved: [String: Data] = [:]
    private let fails: Bool

    init(fails: Bool = false) { self.fails = fails }

    func load<Game: Codable & Sendable>(_ type: Game.Type, name: String) throws -> Game? {
        if fails { throw Problem() }
        return try saved[name].map { try JSONDecoder().decode(type, from: $0) }
    }

    func save<Game: Codable & Sendable>(_ game: Game, name: String) throws {
        if fails { throw Problem() }
        saved[name] = try JSONEncoder().encode(game)
    }
}
