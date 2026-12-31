// The Scores page: wins and losses for each game. Opened from the home screen.
import SwiftUI

struct ScoresView: View {
    @Bindable var records: RecordBook
    @State private var isConfirmingReset = false
    @Environment(\.dismiss) private var dismiss

    private var played: [GameKind] { GameKind.allCases.filter { records.record(for: $0).played > 0 } }

    var body: some View {
        NavigationStack {
            List {
                if records.notice != nil { NoticeBanner(notice: $records.notice) }
                ForEach(played, id: \.self) { kind in
                    Section(kind.title) { lines(records.record(for: kind)) }
                }
                if !played.isEmpty {
                    Section {
                        Button("Reset scores", role: .destructive) { isConfirmingReset = true }
                            .confirmationDialog("Reset scores?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
                                Button("Reset scores", role: .destructive) { Task { await records.reset() } }
                            } message: {
                                Text("Every game goes back to no wins and no losses. This can't be undone. Games you're playing now aren't affected.")
                            }
                    } footer: {
                        Text("Only finished games count.")
                    }
                }
            }
            .overlay {
                if played.isEmpty, records.notice == nil {
                    ContentUnavailableView("No scores yet", systemImage: "trophy",
                                           description: Text("Finish a game and your wins and losses will show here."))
                }
            }
            .navigationTitle("Scores")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    @ViewBuilder
    private func lines(_ record: GameRecord) -> some View {
        LabeledContent("Won", value: "\(record.won) of \(record.played) (\(percent(record)))")
        LabeledContent("Lost", value: "\(record.lost)")
        if record.tied > 0 { LabeledContent("Tied", value: "\(record.tied)") }
        LabeledContent("Wins in a row", value: "\(record.streak) now, \(record.bestStreak) best")
    }

    private func percent(_ record: GameRecord) -> String {
        (Double(record.won) / Double(record.played)).formatted(.percent.precision(.fractionLength(0)))
    }
}

private extension GameKind {
    @MainActor var title: String {
        switch self {
        case .hearts: HeartsVariant.basic.title
        case .blackLady: HeartsVariant.blackLady.title
        case .ginRummy: GinRummyView.title
        case .fiveHundred: FiveHundredView.title
        case .euchre: EuchreView.title
        case .canasta: CanastaView.title
        case .ohHell: OhHellView.title
        case .whist: WhistVersion.whist.title
        case .soloWhist: WhistVersion.solo.title
        case .cribbage: CribbageView.title
        case .pinochle: PinochleView.title
        case .casino: CasinoView.title
        }
    }
}
