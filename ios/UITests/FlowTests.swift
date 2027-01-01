import StoreKitTest
import XCTest

/// Uses the app as a teacher would, and keeps the App Store screenshots. Only the camera and
/// the server are stand-ins (App/Demo.swift): the page is really read, and the purchase goes
/// through StoreKit's local test store.
final class FlowTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(checksUsed: Int, _ arguments: String...) {
        app.launchEnvironment["GRADER_DEMO_CHECKS_USED"] = String(checksUsed)
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(app.buttons["New Answer Key"].waitForExistence(timeout: 20))
    }

    func testCheckingAPaper() {
        launch(checksUsed: 3)
        snapshot("welcome")
        makeKey(named: "Warm-up quiz", snapshot: "3-key")

        app.buttons["Check a Paper"].tap()
        photograph()
        snapshot("4-look-over")

        // Nothing may be sent before the teacher says yes.
        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Not Now"].waitForExistence(timeout: 10))
        XCTAssertTrue(text(containing: "OpenAI, an AI company").exists)
        XCTAssertTrue(text(containing: "Cover names").exists)
        snapshot("5-permission")
        app.buttons["Not Now"].tap()
        XCTAssertTrue(app.buttons["Check This Paper"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["Paper 1"].waitForExistence(timeout: 4))
        XCTAssertTrue(text(containing: "20 free checks a month").exists, "the server hasn't heard from us, so there is no count yet")

        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Allow"].waitForExistence(timeout: 10))
        app.buttons["Allow"].tap()
        XCTAssertTrue(app.navigationBars["Paper 1"].waitForExistence(timeout: 20))
        XCTAssertTrue(text(containing: "70%").exists, "three right and one partly right, of five")
        snapshot("1-marks")

        // The teacher has the last word.
        setFirstMark("Incorrect")
        XCTAssertTrue(text(containing: "50%").waitForExistence(timeout: 5))
        setFirstMark("Correct")
        XCTAssertTrue(text(containing: "70%").waitForExistence(timeout: 5))

        goBack()
        XCTAssertTrue(text(containing: "Paper 1").waitForExistence(timeout: 10))
        snapshot("2-papers")
        goBack()
        XCTAssertTrue(text(containing: "16 of 20 checks left").waitForExistence(timeout: 10))
        snapshot("home")

        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Get Grader Plus"].waitForExistence(timeout: 10))
        snapshot("settings")
        let withdraw = app.buttons["Withdraw Permission"]
        scrollTo(withdraw)
        withdraw.tap()
        XCTAssertTrue(text(containing: "Grader will ask before your next check").waitForExistence(timeout: 5))
    }

    func testSubscribingWhenChecksRunOut() throws {
        let configuration = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Grader", withExtension: "storekit"))
        let appStore = try SKTestSession(contentsOf: configuration)
        appStore.resetToDefaultState()
        appStore.disableDialogs = true
        appStore.clearTransactions()
        defer { appStore.clearTransactions() }

        launch(checksUsed: 20)
        makeKey(named: "Warm-up quiz")
        app.buttons["Check a Paper"].tap()
        photograph()
        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Allow"].waitForExistence(timeout: 10))
        app.buttons["Allow"].tap()

        let subscribe = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Subscribe for'")).firstMatch
        XCTAssertTrue(subscribe.waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Restore Purchases"].exists)
        snapshot("6-plus")
        subscribe.tap()
        // The paper that ran into the limit is checked without starting over.
        XCTAssertTrue(app.navigationBars["Paper 1"].waitForExistence(timeout: 30))
    }

    func testDarkModeAndLargeText() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        launch(checksUsed: 0, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL")
        snapshot("dark-welcome")
        makeKey(named: "Quiz", snapshot: "dark-key")
        app.buttons["Check a Paper"].tap()
        photograph()
        let check = app.buttons["Check This Paper"]
        scrollTo(check)
        snapshot("dark-look-over")
        check.tap()
        XCTAssertTrue(app.buttons["Allow"].waitForExistence(timeout: 10))
        snapshot("dark-permission")
        app.buttons["Allow"].tap()
        XCTAssertTrue(app.navigationBars["Paper 1"].waitForExistence(timeout: 20))
        snapshot("dark-marks")
    }

    // MARK: Helpers

    private func makeKey(named name: String, snapshot picture: String? = nil) {
        scrollTo(app.buttons["New Answer Key"])
        app.buttons["New Answer Key"].tap()
        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(name + "\n")
        photograph()
        let answer = app.descendants(matching: .any)["Answer to question 1"].firstMatch
        scrollTo(answer)
        XCTAssertEqual(answer.value as? String, "7", "the first answer on the page")
        if let picture { snapshot(picture) }
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Check a Paper"].waitForExistence(timeout: 10))
    }

    /// Takes the sample photo, and waits until its text has been read.
    private func photograph() {
        let photo = app.buttons["Choose photos"]
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        photo.tap()
        XCTAssertTrue(text(containing: "Reading the page").waitForNonExistence(timeout: 60))
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        XCTAssertFalse(text(containing: "No text was found").exists)
        XCTAssertFalse(text(containing: "couldn't be read").exists)
    }

    private func setFirstMark(_ mark: String) {
        app.buttons["Mark for question 1"].tap()
        // By label: app.buttons[mark] would also find the marks already on the page, by their value.
        let choice = app.buttons.matching(NSPredicate(format: "label == %@", mark)).firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
    }

    private func text(containing words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    private func goBack() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    private func scrollTo(_ element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists && element.isHittable)
    }

    /// Saves the screen once animations settle.
    private func snapshot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
