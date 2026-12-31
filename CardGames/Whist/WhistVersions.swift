// Whist and Solo Whist behind one tile. Each keeps its own game, and the last one played opens first.
import SwiftUI

/// Raw values are used in a saved file, so they must never change.
enum WhistVersion: String, Codable, CaseIterable, Sendable {
    case whist, solo

    var title: String {
        switch self {
        case .whist: "Whist"
        case .solo: "Solo Whist"
        }
    }
}

@MainActor @Observable
final class WhistVersions {
    /// Nil until the last choice has been read, so the wrong game never flashes up.
    private(set) var version: WhistVersion?
    let whist: WhistModel
    let solo: SoloWhistModel

    /// Permanent: it's the saved file's name.
    @ObservationIgnored private let saveName = "whist-version"
    @ObservationIgnored private let storage: any GameStorage

    init(storage: any GameStorage, records: RecordBook? = nil) {
        self.storage = storage
        whist = WhistModel(storage: storage, records: records)
        solo = SoloWhistModel(storage: storage, records: records)
    }

    func open() async {
        guard version == nil else { return }
        do {
            version = try await storage.load(WhistVersion.self, name: saveName) ?? .whist // Nothing saved yet: Whist comes first.
        } catch {
            version = .whist
            whist.session.notice = Notice(message: "The game you played last couldn't be found, so here's Whist. Your Solo Whist game is still there.",
                                          details: String(describing: error))
        }
    }

    func choose(_ version: WhistVersion) async {
        self.version = version
        do {
            try await storage.save(version, name: saveName)
        } catch {
            let notice = Notice(message: "Your choice couldn't be saved, so the other game may open first next time.", details: String(describing: error))
            if version == .whist { whist.session.notice = notice } else { solo.session.notice = notice }
        }
    }
}

struct WhistScreen: View {
    static let title = WhistVersion.whist.title
    static let summary = "Win more than six tricks with Ben as your partner, or bid for yourself in Solo Whist."

    let versions: WhistVersions

    var body: some View {
        Group {
            switch versions.version {
            case .whist: WhistView(model: versions.whist) { buttons(.whist) }
            case .solo: SoloWhistView(model: versions.solo) { buttons(.solo) }
            case nil: ProgressView("Opening your game…")
            }
        }
        .task { await versions.open() }
    }

    private func buttons(_ version: WhistVersion) -> some View {
        VersionButtons(versions: WhistVersion.allCases, chosen: version, title: \.title,
                       note: version == .whist ? "In Solo Whist you bid and play for yourself" : "Your Whist game is kept while you play this one",
                       hint: "Keeps this game for later") { chosen in
            Task { await versions.choose(chosen) }
        }
    }
}
