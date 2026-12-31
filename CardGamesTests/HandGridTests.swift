// Checks that a full hand fits in two rows, upright and sideways, on cards big enough to tap.
import Testing
@testable import CardGames

@MainActor
struct HandGridTests {
    /// Widths are what's left for the hand on an iPhone 17.
    @Test(arguments: [("upright", 370.0, 46.0, 7), ("sideways", 441.0, 42.0, 9), ("sideways beside piles", 406.0, 42.0, 8)])
    func thirteenCardsFitInTwoRows(why: String, width: Double, minimum: Double, columns: Int) {
        #expect(HandGrid.columns(in: width, minimum: minimum, spacing: 6) == columns, "\(why)")
        #expect(columns * 2 >= 13)
        let card = HandGrid.cardWidth(in: width, minimum: minimum, maximum: 76, spacing: 6)
        #expect(card >= minimum && card * Double(columns) + 6 * Double(columns - 1) <= width + 0.001)
    }

    @Test func aVeryNarrowSpaceStillGetsOneColumn() {
        #expect(HandGrid.columns(in: 20, minimum: 46, spacing: 6) == 1)
    }
}
