// The two seats in games between you and Ann. Shared by Cribbage, Pinochle and Casino.

enum TwoPlayers {
    static let names = ["You", "Ann"]
    static let count = 2

    static func other(than seat: Int) -> Int { 1 - seat }

    /// The heading at the end of a game. Nil is a tie.
    static func winnerText(_ winner: Int?) -> String {
        winner.map { $0 == 0 ? "You win!" : "\(names[$0]) wins" } ?? "It's a tie"
    }
}
