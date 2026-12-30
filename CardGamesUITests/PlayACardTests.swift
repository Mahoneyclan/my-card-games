// The one screen test, run before a release: open the app, start Hearts and play a card.
import XCTest

@MainActor
final class PlayACardTests: XCTestCase {
    func testOpenHeartsAndPlayACard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()

        app.buttons["Hearts"].tap()
        let cards = app.buttons.matching(NSPredicate(format: "label CONTAINS ' of '"))
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 10), "a hand should be dealt")
        XCTAssertEqual(cards.count, 13)

        // The computer players may go first, so wait until one of the cards can be played.
        let playable = cards.matching(NSPredicate(format: "isEnabled == true")).firstMatch
        XCTAssertTrue(playable.waitForExistence(timeout: 20), "it should become your turn")
        let name = playable.label
        playable.tap()
        XCTAssertTrue(app.buttons[name].waitForNonExistence(timeout: 5), "\(name) should leave your hand")
        XCTAssertEqual(cards.count, 12)
    }
}
