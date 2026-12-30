// One side's Canasta sets, as a small tile each, because a side can have dozens of cards down.
import SwiftUI

struct CanastaSetsView: View {
    let title: String
    var note: String?
    let sets: [CanastaSet]
    let redThreeCount: Int
    /// Cards laid this turn, which can still be taken back.
    var laidNow: Set<Card> = []
    var isAdding = false
    /// Nil when the sets can't be changed.
    var tap: ((Rank) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(title): sets").font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
            if let note { Text(note).font(.footnote) }
            if sets.isEmpty, redThreeCount == 0, note == nil { Text("None yet").font(.footnote) }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 8)], alignment: .leading, spacing: 12) {
                ForEach(sets) { set in
                    let isNew = set.cards.contains(where: laidNow.contains)
                    Button { tap?(set.rank) } label: { SetTile(set: set).newTag(isNew) }
                        .buttonStyle(CardButtonStyle())
                        .disabled(tap == nil || !(isAdding || isNew))
                        .accessibilityLabel(SetTile.spokenText(set))
                        .accessibilityHint(isAdding ? "Adds the lifted cards" : isNew ? "Takes back the cards you just laid" : "")
                }
                if redThreeCount > 0 {
                    Tile(heading: "3 × \(redThreeCount)", detail: "Red 3s", colour: Suit.hearts.colour)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(redThreeCount) red 3s")
                }
            }
        }
        .frame(maxWidth: CardGrid.maxWidth, alignment: .leading)
    }
}

private struct SetTile: View {
    let set: CanastaSet

    var body: some View {
        // As on a real table: a finished natural canasta shows red, a mixed one black.
        Tile(heading: "\(set.rank.label) × \(set.cards.count)", detail: Self.detail(set),
             colour: set.isCanasta && set.isNatural ? Suit.hearts.colour : .black, isFilled: set.isCanasta)
    }

    private static func detail(_ set: CanastaSet) -> String {
        if set.isCanasta { return set.isNatural ? "Natural" : "Mixed" }
        return set.wildCount == 0 ? "No wilds" : "\(set.wildCount) wild"
    }

    static func spokenText(_ set: CanastaSet) -> String {
        let kind = set.isCanasta ? (set.isNatural ? ", natural canasta" : ", mixed canasta") : ""
        return "\(set.cards.count) \(set.rank.pluralName), \(set.wildCount) wild\(kind)"
    }
}

private struct Tile: View {
    let heading: String
    let detail: String
    let colour: Color
    var isFilled = false

    var body: some View {
        VStack(spacing: 2) {
            Text(heading).font(.headline)
            Text(detail).font(.caption)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(6)
        .frame(maxWidth: .infinity, minHeight: 52)
        .foregroundStyle(isFilled ? .white : colour)
        .background(isFilled ? colour : .white, in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white, lineWidth: isFilled ? 2 : 0))
    }
}
