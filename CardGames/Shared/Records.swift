// Wins and losses for every game: what's counted, how it's kept, and the words used to show it.
import Foundation
import Observation

/// Everything that has its own record. Raw values are used in the saved file, so they must never change.
enum GameKind: String, CaseIterable, Sendable {
    case hearts, blackLady = "black-lady", ginRummy = "gin-rummy", fiveHundred = "five-hundred", euchre, canasta
    case ohHell = "oh-hell", whist, soloWhist = "solo-whist", cribbage, pinochle, casino
}

/// How a finished game went for the person playing.
enum GameOutcome: Sendable {
    case won, lost, tied

    /// For games where everyone plays for themselves. Nil while nobody has won.
    init?(winners: [Int]) {
        guard !winners.isEmpty else { return nil }
        self = !winners.contains(0) ? .lost : winners.count == 1 ? .won : .tied
    }
}

struct GameRecord: Codable, Equatable, Sendable {
    private(set) var won = 0
    private(set) var lost = 0
    private(set) var tied = 0
    /// Wins in a row up to now.
    private(set) var streak = 0
    private(set) var bestStreak = 0

    var played: Int { won + lost + tied }
    var isConsistent: Bool { [won, lost, tied, streak].allSatisfy { $0 >= 0 } && streak <= bestStreak && bestStreak <= won }

    mutating func count(_ outcome: GameOutcome) {
        switch outcome {
        case .won: won += 1
        case .lost: lost += 1
        case .tied: tied += 1
        }
        streak = outcome == .won ? streak + 1 : 0
        bestStreak = max(bestStreak, streak)
    }

    /// Such as "Won 5 of 12", or nil before the first game is finished.
    var summary: String? { played == 0 ? nil : "Won \(won) of \(played)" }
    /// Shown with a finished game's result, with the run of wins if there is one.
    var fullSummary: String? {
        guard played > 0 else { return nil }
        let record = "Your record: won \(won) of \(played)"
        return streak < 2 ? record : "\(record). \(streak) wins in a row!"
    }
}

@MainActor @Observable
final class RecordBook {
    private(set) var records: [GameKind: GameRecord] = [:]
    var notice: Notice?

    /// Permanent: it's the saved file's name.
    @ObservationIgnored private let saveName = "records"
    @ObservationIgnored private let storage: any GameStorage
    @ObservationIgnored private var opening: Task<Void, Never>?

    init(storage: any GameStorage) { self.storage = storage }

    func record(for kind: GameKind) -> GameRecord { records[kind] ?? GameRecord() }

    /// Opens the saved records once. Safe to call as often as needed.
    func open() async {
        let task = opening ?? Task { await load() }
        opening = task
        await task.value
    }

    func count(_ outcome: GameOutcome, for kind: GameKind) async {
        await open() // Never count before the old records are in, or they'd be lost.
        records[kind, default: GameRecord()].count(outcome)
        await save()
    }

    func reset() async {
        await open()
        records = [:]
        await save()
    }

    private func load() async {
        do {
            guard let saved = try await storage.load([String: GameRecord].self, name: saveName) else { return }
            guard saved.values.allSatisfy(\.isConsistent) else {
                return reportUnreadable("The saved wins and losses don't add up.")
            }
            for (name, record) in saved { if let kind = GameKind(rawValue: name) { records[kind] = record } }
        } catch {
            reportUnreadable(String(describing: error))
        }
    }

    private func save() async {
        do {
            let saved = Dictionary(uniqueKeysWithValues: records.map { ($0.key.rawValue, $0.value) })
            try await storage.save(saved, name: saveName)
        } catch {
            notice = Notice(message: "Your scores couldn't be saved, so the latest results may be lost when you close the app.",
                            details: String(describing: error))
        }
    }

    private func reportUnreadable(_ details: String) {
        notice = Notice(message: "Your saved scores couldn't be opened, so counting starts again.", details: details)
    }
}
