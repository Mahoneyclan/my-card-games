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
        VStack(spacing: 16) {
            Text(title).font(.title2.bold()).multilineTextAlignment(.center)
            Grid(horizontalSpacing: 24, verticalSpacing: 8) {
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
            .lineLimit(1) // Very large text shrinks to fit instead of breaking inside a word or number.
            .minimumScaleFactor(0.4)
            Button(buttonTitle, action: action)
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.white)
                .controlSize(.large)
        }
        .padding()
        .background(.background, in: .rect(cornerRadius: 16))
        .foregroundStyle(Color.primary) // Not `.primary`: that would inherit the table's white.
    }
}
