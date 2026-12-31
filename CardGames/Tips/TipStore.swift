// "Shout me a coffee": three optional tips, bought through Apple, that unlock nothing. Same pattern as IdeaScout.
// If Apple can't supply them (offline, or not set up yet) the list stays empty and the section on About hides itself.
import Foundation
import StoreKit

/// One tip as shown: its name and Apple's price in the player's own currency.
struct Tip: Equatable, Identifiable {
    let id: String
    let name: String
    let price: String
}

enum TipOutcome {
    case thanked
    /// Waiting for a parent's approval. It finishes later on its own.
    case pending
    case cancelled
    /// Apple's signature didn't check out.
    case unverified
}

/// Where tips come from: the App Store in the app, a stand-in in tests.
protocol TipShop: Sendable {
    func tips(_ ids: [String]) async throws -> [Tip]
    func buy(_ id: String) async throws -> TipOutcome
}

@MainActor @Observable
final class TipStore {
    /// Smallest first. The IDs are permanent, and match App Store Connect and store/Tips.storekit.
    static let catalogue = [
        (id: "com.mahoney.mycardgames.tip.small", name: "Small coffee"),
        (id: "com.mahoney.mycardgames.tip.medium", name: "Large coffee"),
        (id: "com.mahoney.mycardgames.tip.large", name: "Coffee and cake")
    ]

    private(set) var tips: [Tip] = []
    /// The tip being bought, so its button can show progress and the others wait.
    private(set) var buying: String?
    private(set) var message: String?
    /// Technical detail for a failure.
    private(set) var details: String?
    private let shop: any TipShop

    init(shop: any TipShop) { self.shop = shop }

    func load() async {
        // The section is optional and nothing depends on it, so without an answer from Apple it just stays hidden.
        let found = (try? await shop.tips(Self.catalogue.map(\.id))) ?? []
        tips = Self.catalogue.compactMap { entry in
            found.first { $0.id == entry.id }.map { Tip(id: $0.id, name: entry.name, price: $0.price) }
        }
    }

    func buy(_ tip: Tip) async {
        guard buying == nil else { return }
        (buying, message, details) = (tip.id, nil, nil)
        defer { buying = nil }
        do {
            message = switch try await shop.buy(tip.id) {
            case .thanked: "Thank you! That really helps."
            case .pending: "Your tip is waiting for approval. Thank you!"
            case .cancelled: nil
            case .unverified: "The App Store couldn't confirm the tip."
            }
        } catch {
            message = "The tip didn't go through."
            details = error.localizedDescription
        }
    }
}

/// The real App Store.
struct AppStoreTipShop: TipShop {
    func tips(_ ids: [String]) async throws -> [Tip] {
        try await Product.products(for: ids).map { Tip(id: $0.id, name: $0.displayName, price: $0.displayPrice) }
    }

    func buy(_ id: String) async throws -> TipOutcome {
        guard let product = try await Product.products(for: [id]).first else { throw StoreKitError.notAvailableInStorefront }
        switch try await product.purchase() {
        case .success(.verified(let transaction)):
            await transaction.finish()
            return .thanked
        case .success(.unverified(let transaction, _)):
            await transaction.finish()
            return .unverified
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .cancelled
        }
    }

    /// Finishes tips that complete later, such as after a parent approves. Apple asks for this to run from launch.
    static func finishLateTips() async {
        for await case .verified(let transaction) in Transaction.updates { await transaction.finish() }
    }
}
