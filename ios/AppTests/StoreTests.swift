import GraderCore
import StoreKit
import StoreKitTest
import XCTest
@testable import Grader

/// Buying, against the local subscription in Grader.storekit. What the server accepts is
/// tested in tests/api/app.test.js.
@MainActor
final class StoreTests: XCTestCase {
    /// Kept for the whole test: StoreKit goes back to the real store when it's released.
    private var session: SKTestSession!
    private var store: Store!

    override func setUp() async throws {
        let configuration = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Grader", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: configuration)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        store = Store(productIDs: Links.plan.subscriptionProductIds)
    }

    override func tearDown() async throws {
        session.clearTransactions()
    }

    func testThePlansTheServerEnforcesAreForSaleYearlyFirst() async throws {
        await store.loadProducts()
        let products = try XCTUnwrap(store.products)
        XCTAssertEqual(products.map(\.id), Links.plan.subscriptionProductIds)
        XCTAssertEqual(products.map(\.priceText), ["$39.99 a year", "$6.99 a month"])
        XCTAssertEqual(Bundle.main.bundleIdentifier, Links.plan.bundleId)
    }

    func testWhatTheYearlyPlanSaves() {
        XCTAssertEqual(Paywall.percentSaved(39.99, against: 83.88), 52)
        XCTAssertEqual(Paywall.percentSaved(59.88, against: 59.88), 0)
    }

    func testOnlyTheYearlyPlanStartsFreeAndOnlyOnce() async throws {
        let yearly = try await product()
        let subscription = try XCTUnwrap(yearly.subscription)
        XCTAssertEqual(subscription.introductoryOffer?.paymentMode, .freeTrial)
        XCTAssertNil(store.products?.last?.subscription?.introductoryOffer)
        let before = await subscription.isEligibleForIntroOffer
        XCTAssertTrue(before)
        await store.buy(yearly)
        let after = await subscription.isEligibleForIntroOffer
        XCTAssertFalse(after)
    }

    func testBuyingGivesTheServerApplesSignedRecord() async throws {
        await store.refresh()
        XCTAssertFalse(store.isSubscribed)
        await store.buy(try await product())
        XCTAssertTrue(store.isSubscribed)
        XCTAssertNil(store.message)

        let relaunched = Store(productIDs: Links.plan.subscriptionProductIds)
        XCTAssertFalse(relaunched.isSubscribed, "a subscription is read from StoreKit, never assumed")
        await relaunched.refresh()
        let signed = try XCTUnwrap(relaunched.subscription)
        XCTAssertEqual(signed.split(separator: ".").count, 3, "header, record and signature")
    }

    func testAFailedPurchaseUnlocksNothingAndSaysSo() async throws {
        let product = try await product()
        session.failTransactionsEnabled = true
        await store.buy(product)
        XCTAssertFalse(store.isSubscribed)
        XCTAssertNotNil(store.message)
        XCTAssertFalse(store.isWorking)
    }

    func testAPurchaseWaitingForApprovalUnlocksNothing() async throws {
        let product = try await product()
        session.askToBuyEnabled = true
        await store.buy(product)
        XCTAssertFalse(store.isSubscribed)
        XCTAssertNotNil(store.message)
    }

    func testARefundEndsPlus() async throws {
        await store.buy(try await product())
        XCTAssertTrue(store.isSubscribed)
        let purchase = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: purchase.identifier)
        // Arrives through Transaction.updates, as it would from Apple.
        let deadline = Date().addingTimeInterval(10)
        while store.isSubscribed, Date() < deadline { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertFalse(store.isSubscribed)
    }

    private func product() async throws -> Product {
        await store.loadProducts()
        return try XCTUnwrap(store.products?.first)
    }
}
