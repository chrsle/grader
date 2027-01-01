import StoreKit
import SwiftUI

/// The purchase screen. Prices, periods and free trials come from the App Store, and the amount
/// that is charged is always the largest price shown, as Apple requires.
struct Paywall: View {
    struct Benefit {
        let symbol: String
        let text: String

        init(_ text: String, symbol: String) {
            self.text = text
            self.symbol = symbol
        }
    }

    let symbol: String
    let title: String
    let benefits: [Benefit]
    /// What someone keeps without paying.
    var note: String?
    /// The best value first: it starts out chosen. Nil while loading, empty if the App Store had none.
    let products: [Product]?
    let isWorking: Bool
    let message: String?
    let terms: URL
    let privacy: URL
    let buy: @MainActor (Product) async -> Void
    let restore: @MainActor () async -> Void
    let reload: @MainActor () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var plans: [Plan]?
    @State private var chosenID: Product.ID?
    @ScaledMetric private var iconWidth = 26

    private var chosen: Plan? { plans?.first { $0.id == chosenID } ?? plans?.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: symbol)
                            .font(.system(size: 44))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        Text(title)
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(benefits, id: \.text) { benefit in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Image(systemName: benefit.symbol)
                                    .foregroundStyle(.tint)
                                    .frame(width: iconWidth)
                                    .accessibilityHidden(true)
                                Text(benefit.text)
                            }
                        }
                    }
                    if let plans, plans.count > 1 {
                        VStack(spacing: 12) {
                            ForEach(plans) { plan in
                                Button { chosenID = plan.id } label: { PlanRow(plan: plan, isChosen: plan.id == chosen?.id) }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(plan.id == chosen?.id ? .isSelected : [])
                            }
                        }
                    }
                    if let chosen { smallPrint(chosen) }
                    HStack(spacing: 24) {
                        Button("Restore Purchases") { Task { await restore() } }
                        Link("Terms", destination: terms)
                        Link("Privacy", destination: privacy)
                    }
                    .font(.footnote)
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .mainBar { action }
            .disabled(isWorking)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .task(id: products?.map(\.id)) { await readPlans() }
    }

    @ViewBuilder private var action: some View {
        if let message { Text(message) }
        if let chosen {
            Text(chosen.priceLine).font(.headline)
            Button { Task { await buy(chosen.product) } } label: { WideLabel(chosen.actionTitle, isWorking: isWorking) }
                .mainButton()
            Text(chosen.product.subscription == nil ? "One payment. No subscription." : "Cancel any time in Settings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else if products?.isEmpty == true {
            Text("The App Store didn't return the price. Check your connection and try again.")
            Button { Task { await reload() } } label: { WideLabel("Try Again") }
                .mainButton()
        } else {
            ProgressView("Getting the price…")
        }
    }

    private func smallPrint(_ plan: Plan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let note { Text(note) }
            if let trial = plan.trial {
                let end = Calendar.current.date(byAdding: .day, value: trial, to: .now) ?? .now
                Text("You pay nothing today. On \(end.formatted(.dateTime.month(.wide).day())) the App Store charges \(plan.product.displayPrice), unless you cancel at least a day before.")
            }
            if plan.product.subscription != nil {
                Text("Renews at \(plan.product.priceText) until you cancel, in the Settings app under your name, then Subscriptions. Payment is charged to your Apple Account.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    /// Rounded down, so it never promises too much.
    static func percentSaved(_ price: Decimal, against dearest: Decimal) -> Int {
        // Not NSDecimalNumber.intValue, which gives 0 for a number with this many digits.
        Int(NSDecimalNumber(decimal: (dearest - price) / dearest * 100).doubleValue)
    }

    private func readPlans() async {
        guard let products else { return plans = nil }
        // The cost of a year on the dearest plan, to compare the others with.
        let dearest = products.compactMap(\.pricePerYear).max()
        var found: [Plan] = []
        for product in products {
            var trial: Int?
            if let subscription = product.subscription, let offer = subscription.introductoryOffer,
               offer.paymentMode == .freeTrial, await subscription.isEligibleForIntroOffer {
                trial = offer.period.days
            }
            var saving: Int?
            if let dearest, let price = product.pricePerYear, price < dearest {
                saving = Self.percentSaved(price, against: dearest)
            }
            found.append(Plan(product: product, trial: trial, saving: saving))
        }
        plans = found
    }
}

private struct Plan: Identifiable {
    let product: Product
    /// Days free, if this Apple Account can still have them.
    let trial: Int?
    /// Percent, against the plan that costs most over a year.
    let saving: Int?

    var id: Product.ID { product.id }

    var name: String {
        switch product.subscription?.subscriptionPeriod.unit {
        case .year: "Yearly"
        case .month: "Monthly"
        case .week: "Weekly"
        default: product.displayName
        }
    }

    var priceLine: String {
        if let trial { return "\(trial) days free, then \(product.priceText)" }
        return product.priceText
    }

    var actionTitle: String {
        if trial != nil { return "Start Free Trial" }
        return product.subscription == nil ? "Unlock for \(product.displayPrice)" : "Subscribe"
    }

    /// Always smaller than the real price: "7 days free · $3.33 a month".
    var details: String? {
        var parts: [String] = []
        if let trial { parts.append("\(trial) days free") }
        if product.subscription?.subscriptionPeriod.unit == .year, let price = product.pricePerYear {
            parts.append("\((price / 12).formatted(product.priceFormatStyle)) a month")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private struct PlanRow: View {
    let plan: Plan
    let isChosen: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                ViewThatFits(in: .horizontal) {
                    HStack { heading }
                    VStack(alignment: .leading, spacing: 3) { heading }
                }
                Text(plan.product.priceText).font(.headline)
                if let details = plan.details {
                    Text(details).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(.tint, lineWidth: 2)
                .opacity(isChosen ? 1 : 0)
        }
        .contentShape(.rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var heading: some View {
        Text(plan.name).foregroundStyle(.secondary)
        if let saving = plan.saving {
            Text("Save \(saving)%")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.tint.opacity(0.15), in: .capsule)
        }
    }
}

extension Product {
    /// "$4.99 a month", with both parts from the App Store. Just the price if it's paid once.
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

    fileprivate var pricePerYear: Decimal? {
        guard let period = subscription?.subscriptionPeriod else { return nil }
        let times: Decimal
        switch period.unit {
        case .year: times = 1
        case .month: times = 12
        case .week: times = 52
        default: return nil
        }
        return price * times / Decimal(period.value)
    }
}

private extension Product.SubscriptionPeriod {
    var days: Int {
        switch unit {
        case .day: value
        case .week: value * 7
        case .month: value * 30
        case .year: value * 365
        @unknown default: value
        }
    }
}
