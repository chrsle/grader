import Foundation
import GraderCore
import Observation
import StoreKit

/// Sells Grader Plus. Nothing here unlocks anything: the server reads Apple's signed proof
/// with every check and decides how many are allowed. Nothing about a purchase is saved.
@MainActor
@Observable
final class Store {
    enum Offer {
        case loading, unavailable
        case ready(Product)
    }

    private(set) var offer = Offer.loading
    private(set) var isWorking = false
    /// Something to tell the person about their purchase.
    private(set) var message: String?
    /// Apple's signed record of the active subscription. Nil without one.
    private(set) var subscription: String?

    var isSubscribed: Bool { subscription != nil }

    @ObservationIgnored private let productID: String
    @ObservationIgnored private var updates: Task<Void, Never>?

    init(productID: String) {
        self.productID = productID
        // Renewals, refunds, Ask to Buy approvals and purchases made elsewhere arrive here.
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
    }

    /// Reads the subscription from the App Store's own verified list, which leaves out
    /// anything expired or refunded.
    func refresh() async {
        var signed: String?
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == productID {
                signed = result.jwsRepresentation
            }
        }
        subscription = signed
    }

    func loadOffer() async {
        if case .ready = offer { return }
        offer = .loading
        if let product = try? await Product.products(for: [productID]).first {
            offer = .ready(product)
        } else {
            offer = .unavailable
        }
    }

    func buy(_ product: Product) async {
        await work {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await refresh()
                await transaction.finish()
            case .success(.unverified):
                message = "The App Store couldn't confirm this purchase, so nothing was unlocked. Try Restore Purchases."
            case .pending:
                message = "Your purchase is waiting for approval. Grader Plus starts as soon as it's approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        }
    }

    func restore() async {
        await work {
            try await AppStore.sync()
            await refresh()
            message = isSubscribed ? "Grader Plus is active." : "No active Grader Plus subscription was found for this Apple Account."
        }
    }

    func clearMessage() { message = nil }

    /// What the server needs to trust a check. It verifies both with Apple's certificate.
    func proof() async throws -> AppStoreProof {
        await refresh()
        let app = try await AppTransaction.shared
        guard case .verified = app else { throw CheckError.appNotVerified }
        return AppStoreProof(appTransaction: app.jwsRepresentation, subscription: subscription)
    }

    /// Asks the App Store for a fresh record of this download. Only after a tap, because it
    /// can ask for the Apple Account password.
    func confirmApp() async -> Bool {
        (try? await AppTransaction.refresh()) != nil
    }

    private func work(_ action: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        message = nil
        defer { isWorking = false }
        do {
            try await action()
        } catch StoreKitError.userCancelled {
            // Closing the App Store's sign-in isn't an error.
        } catch {
            message = "The App Store couldn't do that. Nothing was unlocked. Please try again."
        }
    }
}

extension Product {
    /// "$4.99 a month", with both parts from the App Store.
    var priceText: String {
        guard let period = subscription?.subscriptionPeriod else { return displayPrice }
        let unit = switch period.unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        @unknown default: "period"
        }
        return period.value == 1 ? "\(displayPrice) a \(unit)" : "\(displayPrice) every \(period.value) \(unit)s"
    }
}
