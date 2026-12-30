// Saves and loads unfinished games. Shared by every game; each game picks its own permanent name.
import Foundation

protocol GameStorage: Sendable {
    /// Returns nil when nothing has been saved under this name yet.
    func load<Game: Codable & Sendable>(_ type: Game.Type, name: String) async throws -> Game?
    func save<Game: Codable & Sendable>(_ game: Game, name: String) async throws
}

/// One small JSON file per game, on this device. An actor, so file work stays off the main thread.
actor FileGameStorage: GameStorage {
    private let folder: URL

    init(folder: URL = .applicationSupportDirectory.appending(path: "SavedGames")) {
        self.folder = folder
    }

    func load<Game: Codable & Sendable>(_ type: Game.Type, name: String) throws -> Game? {
        let data: Data
        do {
            data = try Data(contentsOf: file(name))
        } catch CocoaError.fileReadNoSuchFile {
            return nil // Nothing saved yet: normal the first time a game is opened.
        }
        return try JSONDecoder().decode(type, from: data)
    }

    func save<Game: Codable & Sendable>(_ game: Game, name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(game).write(to: file(name), options: .atomic)
    }

    private func file(_ name: String) -> URL {
        folder.appending(path: "\(name).json")
    }
}
