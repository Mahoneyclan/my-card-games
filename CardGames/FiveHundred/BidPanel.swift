// Choosing a bid in Five Hundred: the number of tricks, then the suit, then Bid or Pass.
import SwiftUI

struct BidPanel: View {
    let legalBids: [Bid]
    let call: (Bid?) -> Void
    @State private var chosenTricks: Int?
    @State private var chosenStrain: Strain?

    private var tricks: Int? { chosenTricks ?? legalBids.first?.tricks }

    private var bid: Bid? {
        guard let tricks, let chosenStrain else { return nil }
        let bid = Bid(tricks: tricks, strain: chosenStrain)
        return legalBids.contains(bid) ? bid : nil
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(6...10, id: \.self) { number in
                    Button("\(number)") { chosenTricks = number }
                        .buttonStyle(ChoiceStyle(isChosen: tricks == number))
                        .disabled(!legalBids.contains { $0.tricks == number })
                        .accessibilityLabel("\(number) tricks")
                }
            }
            HStack(spacing: 8) {
                ForEach(Strain.allCases, id: \.self) { strain in
                    Button { chosenStrain = strain } label: { StrainLabel(strain: strain) }
                        .buttonStyle(ChoiceStyle(isChosen: chosenStrain == strain))
                        .disabled(tricks.map { !legalBids.contains(Bid(tricks: $0, strain: strain)) } != false)
                        .accessibilityLabel(strain.name)
                }
            }
            TableButtonRow {
                Button("Pass") { call(nil) }
                Button(bid.map { "Bid \($0.name) for \($0.value)" } ?? "Bid") { call(bid) }.disabled(bid == nil)
            }
        }
        .frame(maxWidth: 420)
    }
}

private struct StrainLabel: View {
    let strain: Strain

    var body: some View {
        if let suit = strain.suit {
            Image(systemName: suit.symbolName).foregroundStyle(suit.colour)
        } else {
            Text("NT")
        }
    }
}

extension Bid {
    var name: String { "\(tricks) \(strain.name)" }
    var shortName: String { "\(tricks) \(strain.symbol)" }
}
