import GraderCore
import SwiftUI

/// Offers Grader Plus. The price and period come from the App Store.
struct PaywallView: View {
    /// Called once the subscription is active, just before this closes.
    var onSubscribed: () -> Void = {}

    @Environment(GraderModel.self) private var grader
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Text("Grader Plus")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: 14) {
                        Label("Check up to \(grader.plan.plusChecksPerMonth.formatted()) papers a month", systemImage: "checkmark.circle")
                        Label("Without it, you get \(grader.plan.freeChecksPerMonth) checks every month", systemImage: "calendar")
                        Label("Everything else is the same for everyone: keys, marks, grading options and spreadsheets", systemImage: "square.and.arrow.up")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    offer
                    if let message = store.message {
                        Text(message).multilineTextAlignment(.center)
                    }
                    Button("Restore Purchases") { Task { await store.restore() } }
                    HStack(spacing: 24) {
                        Link("Terms of use", destination: Links.terms)
                        Link("Privacy policy", destination: Links.privacy)
                    }
                    .font(.footnote)
                }
                .padding(24)
                .disabled(store.isWorking)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task {
            store.clearMessage()
            await store.loadOffer()
        }
        .onChange(of: store.isSubscribed) { _, isSubscribed in
            guard isSubscribed else { return }
            onSubscribed()
            dismiss()
        }
    }

    @ViewBuilder private var offer: some View {
        switch store.offer {
        case .loading:
            ProgressView("Getting the price…")
        case .unavailable:
            Text("The App Store didn't return the price. Check your connection and try again.")
                .multilineTextAlignment(.center)
            Button("Try Again") { Task { await store.loadOffer() } }
                .buttonStyle(PrimaryButtonStyle())
        case .ready(let product):
            Button { Task { await store.buy(product) } } label: {
                if store.isWorking {
                    ProgressView().tint(.white)
                } else {
                    Text("Subscribe for \(product.priceText)")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            Text("Renews at \(product.priceText) until you cancel. Cancel at least a day before it renews, in the Settings app under your name, then Subscriptions. Payment is charged to your Apple Account.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}
