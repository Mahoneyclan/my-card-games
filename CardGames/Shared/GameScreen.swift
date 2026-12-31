// The frame around every game: title, opening message, Rules, and "New" with its confirmation.
import SwiftUI

/// One of the versions offered when a game starts again.
struct NewGameChoice: Identifiable {
    let title: String
    let start: () -> Void
    var id: String { title }
}

struct GameScreen<Game: CardGame, Table: View>: View {
    let title: String
    let rules: GameRules
    @Bindable var session: GameSession<Game>
    /// Left empty by a game with only one version.
    var newGameChoices: [NewGameChoice] = []
    @ViewBuilder let table: (Game, Binding<Notice?>) -> Table
    @State private var isConfirmingNewGame = false
    @State private var isShowingRules = false

    var body: some View {
        Group {
            if let game = session.game {
                table(game, $session.notice)
                    .environment(\.recordSummary, game.outcome == nil ? nil : session.records?.record(for: game.kind).fullSummary)
            } else {
                ProgressView("Opening your game…")
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Rules") { isShowingRules = true }
                .sheet(isPresented: $isShowingRules) { RulesView(title: title, rules: rules) }
            Button("New") { isConfirmingNewGame = true } // Short, so the longest title fits beside it.
                .accessibilityLabel("New game")
                .disabled(session.game == nil)
                .confirmationDialog("Start a new game?", isPresented: $isConfirmingNewGame, titleVisibility: .visible) {
                    if newGameChoices.isEmpty {
                        Button("New game", role: .destructive) { session.newGame() }
                    }
                    ForEach(newGameChoices) { choice in
                        Button(choice.title, role: .destructive, action: choice.start)
                    }
                } message: {
                    Text("This game and its scores will be lost.")
                }
        }
        .task { await session.start() }
    }
}

extension EnvironmentValues {
    /// Wins so far, shown with the result once a whole game is over.
    @Entry var recordSummary: String?
}

/// Buttons that sit on the green table.
struct TableButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .lineLimit(1)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .foregroundStyle(.black)
            .background(.white.opacity(configuration.isPressed ? 0.7 : 1), in: .capsule)
            .opacity(isEnabled ? 1 : 0.45)
    }
}

/// What you can do now, in one row, or stacked when the text is too large to fit.
struct TableButtonRow<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { buttons }
            VStack(spacing: 8) { buttons }
        }
        .buttonStyle(TableButtonStyle())
    }
}
