// Lays out a hand: equal cards in as many columns as fit, with every row centred. Shared by every game.
import SwiftUI

struct HandGrid: Layout {
    var minimumWidth = 46.0
    var maximumWidth = 76.0
    var spacing = 6.0
    var rowSpacing = CardGrid.rowSpacing

    private struct Row {
        var indices: Range<Int>
        var height: CGFloat
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 360, height: 0)).width
        let rows = rows(width: width, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + rowSpacing * Double(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let card = Self.cardWidth(in: bounds.width, minimum: minimumWidth, maximum: maximumWidth, spacing: spacing)
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            let used = Double(row.indices.count) * (card + spacing) - spacing
            var x = bounds.minX + (bounds.width - used) / 2
            for index in row.indices {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: card, height: nil))
                x += card + spacing
            }
            y += row.height + rowSpacing
        }
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        let columns = Self.columns(in: width, minimum: minimumWidth, spacing: spacing)
        let card = Self.cardWidth(in: width, minimum: minimumWidth, maximum: maximumWidth, spacing: spacing)
        return stride(from: 0, to: subviews.count, by: columns).map { start in
            let indices = start..<min(start + columns, subviews.count)
            let height = indices.map { subviews[$0].sizeThatFits(ProposedViewSize(width: card, height: nil)).height }.max() ?? 0
            return Row(indices: indices, height: height)
        }
    }

    static func columns(in width: Double, minimum: Double, spacing: Double) -> Int {
        max(1, Int((width + spacing) / (minimum + spacing)))
    }

    /// The same however many cards are left, so they don't change size as you play.
    static func cardWidth(in width: Double, minimum: Double, maximum: Double, spacing: Double) -> Double {
        let count = Double(columns(in: width, minimum: minimum, spacing: spacing))
        return min(maximum, (width - spacing * (count - 1)) / count)
    }
}
