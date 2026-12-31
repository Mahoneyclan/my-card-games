// Runs any game for its screen: opening the saved game, computer turns, pauses, saving and problem messages.
import Foundation
import Observation

protocol CardGame: Codable, Equatable, Sendable {
    /// Checks a loaded game makes sense, so a damaged save can't crash the app.
    var isConsistent: Bool { get }
    /// Which record a finished game counts towards.
    var kind: GameKind { get }
    /// How it went for the person in seat 0. Nil until the whole game is over.
    var outcome: GameOutcome? { get }
}

/// Something that happens by itself after a pause, such as a computer player's turn.
struct AutomaticStep<Game> {
    let wait: Duration
    let move: (inout Game) throws -> Void
}

@MainActor @Observable
final class GameSession<Game: CardGame> {
    typealias Pause = @Sendable (Duration) async -> Void

    private(set) var game: Game?
    var notice: Notice?
    /// Goes up with each new game, so a screen can tell its choices belong to an old one.
    private(set) var newGames = 0
    /// Nil in tests and previews that don't need wins and losses.
    @ObservationIgnored let records: RecordBook?

    /// Permanent: it's the saved game's file name.
    @ObservationIgnored private let saveName: String
    @ObservationIgnored private let storage: any GameStorage
    @ObservationIgnored private let pause: Pause
    @ObservationIgnored private let deal: () -> Game
    @ObservationIgnored private let nextStep: (Game) -> AutomaticStep<Game>?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var hasReportedSaveProblem = false
    /// A game that has just finished and isn't in the records yet.
    @ObservationIgnored private var finished: (kind: GameKind, outcome: GameOutcome)?
    @ObservationIgnored private var runner: Task<Void, Never>?

    /// `nextStep` returns nil when the game is waiting for the person.
    init(saveName: String, storage: any GameStorage, records: RecordBook? = nil, pause: Pause? = nil,
         deal: @escaping () -> Game, nextStep: @escaping (Game) -> AutomaticStep<Game>?) {
        self.saveName = saveName
        self.storage = storage
        self.records = records
        self.pause = pause ?? { try? await Task.sleep(for: $0) } // Only fails if cancelled; it never is.
        self.deal = deal
        self.nextStep = nextStep
    }

    /// Opens the saved game, or deals a new one. Safe to call each time the screen appears.
    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        do {
            if let saved = try await storage.load(Game.self, name: saveName) {
                if saved.isConsistent {
                    game = saved
                } else {
                    reportUnreadableSave("The saved cards or scores don't add up.")
                }
            }
        } catch {
            reportUnreadableSave(String(describing: error))
        }
        if game == nil { game = deal() }
        run()
    }

    func newGame() { begin(deal()) }

    /// Drops the current game for this one. For games with a choice of version.
    func begin(_ fresh: Game) {
        newGames += 1
        game = fresh
        run()
    }

    /// Makes the person's move, then lets the game carry on.
    func perform(_ move: (inout Game) throws -> Void) {
        apply(move)
        run()
    }

    /// Waits until the person is needed. Used by tests.
    func settle() async {
        await runner?.value
    }

    private func apply(_ move: (inout Game) throws -> Void) {
        guard var changed = game else { return }
        do {
            try move(&changed)
            // Counted only at the moment it ends, so opening a finished game again never counts it twice.
            if game?.outcome == nil, let outcome = changed.outcome { finished = (changed.kind, outcome) }
            game = changed
        } catch {
            notice = Notice(message: "That move couldn't be made.", details: String(describing: error))
        }
    }

    /// One loop at a time saves each change and takes automatic steps until the person is needed.
    private func run() {
        guard runner == nil else { return }
        runner = Task {
            while let current = game {
                await save(current)
                await countFinishedGame()
                guard game == current else { continue } // Changed while saving: save the newer game.
                guard let step = nextStep(current) else { break }
                await pause(step.wait)
                guard game == current else { continue } // A new game was started during the pause.
                apply(step.move)
                if game == current { break } // Nothing moved: stop rather than repeat a failed move forever.
            }
            runner = nil
        }
    }

    private func countFinishedGame() async {
        guard let (kind, outcome) = finished else { return }
        finished = nil
        await records?.count(outcome, for: kind)
    }

    private func save(_ game: Game) async {
        do {
            try await storage.save(game, name: saveName)
        } catch {
            guard !hasReportedSaveProblem else { return } // Say it once, not after every card.
            hasReportedSaveProblem = true
            notice = Notice(message: "Your game couldn't be saved. You can keep playing, but it may be lost when you close the app.",
                            details: String(describing: error))
        }
    }

    private func reportUnreadableSave(_ details: String) {
        notice = Notice(message: "Your saved game couldn't be opened, so a new one has been dealt.", details: details)
    }
}
