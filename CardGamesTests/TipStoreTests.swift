// Checks the optional tips with a stand-in App Store: order and names, hiding when there are none, and what each result says.
import Foundation
import Testing
@testable import CardGames

private struct FakeShop: TipShop {
    var loading: Result<[Tip], URLError> = .success([
        Tip(id: "com.mahoney.mycardgames.tip.large", name: "Big", price: "A$9.99"),
        Tip(id: "com.mahoney.mycardgames.tip.small", name: "Small", price: "A$1.99"),
        Tip(id: "com.other.unknown", name: "?", price: "A$1")
    ])
    var buying: Result<TipOutcome, URLError> = .success(.thanked)

    func tips(_ ids: [String]) async throws -> [Tip] { try loading.get() }
    func buy(_ id: String) async throws -> TipOutcome { try buying.get() }
}

@MainActor
struct TipStoreTests {
    @Test func tipsAreInOrderWithOurNamesAndApplesPrices() async {
        let store = TipStore(shop: FakeShop())
        await store.load()
        #expect(store.tips.map(\.name) == ["Small coffee", "Coffee and cake"])
        #expect(store.tips.map(\.price) == ["A$1.99", "A$9.99"])
    }

    @Test func thereAreNoTipsWhenTheAppStoreCannotBeReached() async {
        let store = TipStore(shop: FakeShop(loading: .failure(URLError(.notConnectedToInternet))))
        await store.load()
        #expect(store.tips.isEmpty)
    }

    @Test(arguments: [(TipOutcome.thanked, "Thank you! That really helps."), (.pending, "Your tip is waiting for approval. Thank you!"),
                      (.cancelled, nil), (.unverified, "The App Store couldn't confirm the tip.")] as [(TipOutcome, String?)])
    func eachResultSaysWhatHappened(outcome: TipOutcome, message: String?) async {
        let store = TipStore(shop: FakeShop(buying: .success(outcome)))
        await store.load()
        await store.buy(store.tips[0])
        #expect(store.message == message)
        #expect(store.details == nil && store.buying == nil)
    }

    @Test func aFailureSaysSoAndKeepsTheDetail() async {
        let store = TipStore(shop: FakeShop(buying: .failure(URLError(.timedOut))))
        await store.load()
        await store.buy(store.tips[0])
        #expect(store.message == "The tip didn't go through.")
        #expect(store.details != nil && store.buying == nil)
    }

    /// A wrong product ID would hide the tip without any error.
    @Test func productIDsMatchTheStoreFile() throws {
        struct File: Decodable { struct Product: Decodable { let productID: String }; let products: [Product] }
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "Tips", withExtension: "storekit"))
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        #expect(file.products.map(\.productID) == TipStore.catalogue.map(\.id))
    }
}

private final class BundleMarker {}
