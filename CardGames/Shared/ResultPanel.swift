// Shown when a hand or a game ends: what everyone scored, and one button to carry on. Shared by every game.
import SwiftUI

extension Seats {
    /// The heading at the end of a game where everyone plays for themselves.
    static func winnerText(_ winners: [Int]) -> String {
        if winners == [0] { return "You win!" }
        let names = winners.map { names[$0] }.formatted(.list(type: .and))
        return winners.count == 1 ? "\(names) wins" : "It's a tie: \(names)"
    }
}

/// The white card with a heading, lines of scores and a button.
struct ResultCard<Lines: View>: View {
    let title: String
    let buttonTitle: String
    let action: () -> Void
    @ViewBuilder let lines: Lines
    @Environment(\.recordSummary) private var recordSummary
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        VStack(spacing: isSideBySide ? 8 : 16) {
            Text(title).font(.title2.bold()).multilineTextAlignment(.center)
            Grid(horizontalSpacing: isSideBySide ? 14 : 24, verticalSpacing: isSideBySide ? 3 : 8) { lines }
                .font(isSideBySide ? .subheadline : .body)
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(1) // Very large text shrinks to fit instead of breaking inside a word or number.
                .minimumScaleFactor(0.4)
            if let recordSummary { Text(recordSummary).font(.subheadline).multilineTextAlignment(.center) }
            Button(buttonTitle, action: action)
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.white)
                .controlSize(.large)
        }
        .padding(isSideBySide ? 12 : 16)
        .background(.background, in: .rect(cornerRadius: 16))
        .foregroundStyle(Color.primary) // Not `.primary`: that would inherit the table's white.
    }
}

struct ResultPanel: View {
    struct Row: Identifiable {
        let id: Int
        let name: String
        let thisHand: Int
        let total: Int
    }

    let title: String
    var nameHeading = "Player"
    let rows: [Row]
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        ResultCard(title: title, buttonTitle: buttonTitle, action: action) {
            GridRow {
                Text(nameHeading).gridColumnAlignment(.leading)
                Text("This hand").gridColumnAlignment(.trailing)
                Text("Total").gridColumnAlignment(.trailing)
            }
            .font(.subheadline.bold())
            ForEach(rows) { row in
                GridRow {
                    Text(row.name)
                    Text(row.thisHand, format: .number.sign(strategy: .always()))
                    Text("\(row.total)").bold()
                }
                .monospacedDigit()
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// The heading of a score sheet with a column each for you and Ann.
struct TwoPlayerHeading: View {
    var body: some View {
        GridRow {
            Text("Points").gridColumnAlignment(.leading)
            ForEach(TwoPlayers.names, id: \.self) { Text($0).gridColumnAlignment(.trailing) }
        }
        .font(.subheadline.bold())
        .accessibilityHidden(true) // Each line says whose points they are.
    }
}

/// One line of that score sheet: a reason, and what each player scored for it.
struct TwoPlayerLine: View {
    let name: String
    let values: [Int]
    var isTotal = false

    var body: some View {
        GridRow {
            Text(name).lineLimit(2)
            ForEach(values.indices, id: \.self) { Text("\(values[$0])") }
        }
        .fontWeight(isTotal ? .bold : .regular)
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name). " + values.indices.map { "\(TwoPlayers.names[$0]): \(values[$0])" }.joined(separator: ", "))
    }
}
