// The Rules page every game has, always under the same headings.
import SwiftUI

struct GameRules {
    let aim: String
    let cards: [String]
    let play: [String]
    let scoring: [String]
    /// How to use the screen, what the computer players do, and choices the rulebook leaves open.
    let inThisApp: [String]
}

struct RulesView: View {
    let title: String
    let rules: GameRules
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                section("Aim", [rules.aim])
                section("The cards", rules.cards)
                section("How to play", rules.play)
                section("Scoring", rules.scoring)
                section("How this app plays it", rules.inThisApp)
            }
            .navigationTitle("\(title) rules")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func section(_ heading: String, _ points: [String]) -> some View {
        Section(heading) {
            ForEach(points, id: \.self) { Text($0) }
        }
    }
}
