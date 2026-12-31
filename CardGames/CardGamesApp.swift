// The app's entry point: opens the main window.
import SwiftUI

@main
struct CardGamesApp: App {
    private let storage: any GameStorage = {
        #if DEBUG
        // The UI test starts with no saved games and never touches real ones.
        if CommandLine.arguments.contains("-ui-testing") {
            return FileGameStorage(folder: .temporaryDirectory.appending(path: UUID().uuidString))
        }
        #endif
        return FileGameStorage()
    }()

    var body: some Scene {
        WindowGroup {
            ContentView(storage: storage)
                .task { await AppStoreTipShop.finishLateTips() }
        }
    }
}
