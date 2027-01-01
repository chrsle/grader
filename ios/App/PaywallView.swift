import GraderCore
import SwiftUI

/// Offers Grader Plus.
struct PaywallView: View {
    /// Called once the subscription is active, just before this closes.
    var onSubscribed: () -> Void = {}

    @Environment(GraderModel.self) private var grader
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Paywall(
            symbol: "checkmark.seal.fill",
            title: "Mark the whole stack",
            benefits: [
                .init("Check up to \(grader.plan.plusChecksPerMonth.formatted()) papers a month: every class, every quiz", symbol: "square.stack.3d.up.fill"),
                .init("A suggested mark and a short reason for every question", symbol: "checkmark.circle.fill"),
                .init("You have the last word, and marks go straight to a spreadsheet", symbol: "tablecells.fill"),
            ],
            note: "Without Grader Plus you can check \(grader.plan.freeChecksPerMonth) papers a month. Your keys and marks stay yours either way.",
            products: store.products,
            isWorking: store.isWorking,
            message: store.message,
            terms: Links.terms,
            privacy: Links.privacy,
            buy: store.buy,
            restore: store.restore,
            reload: store.loadProducts
        )
        .task {
            store.clearMessage()
            await store.loadProducts()
        }
        .onChange(of: store.isSubscribed) { _, isSubscribed in
            guard isSubscribed else { return }
            onSubscribed()
            dismiss()
        }
    }
}
