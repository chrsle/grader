import StoreKitTest
import XCTest

/// Uses the app as a teacher would, and keeps the App Store screenshots. Only the camera and
/// the server are stand-ins (App/Demo.swift): the page is really read, and the purchase goes
/// through StoreKit's local test store.
final class FlowTests: AppTestCase {
    /// Nothing may be sent before the teacher says yes, and saying no first loses nothing.
    func testAskingBeforeSending() {
        launch(checksUsed: 3)
        makeKey(named: "Warm-up quiz")
        app.buttons["Check a Paper"].tap()
        photograph()
        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Not Now"].waitForExistence(timeout: 10))
        XCTAssertTrue(text(containing: "OpenAI, an AI company").exists)
        XCTAssertTrue(text(containing: "Cover names").exists)
        snapshot("5-permission")
        app.buttons["Not Now"].tap()
        XCTAssertTrue(app.buttons["Check This Paper"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["Paper 1"].waitForExistence(timeout: 4))
        XCTAssertTrue(text(containing: "5 free checks a month").exists, "the server hasn't heard from us, so there is no count yet")

        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Allow"].waitForExistence(timeout: 10))
        app.buttons["Allow"].tap()
        XCTAssertTrue(app.navigationBars["Paper 1"].waitForExistence(timeout: 20))
    }

    func testCheckingAPaper() {
        launch(checksUsed: 3)
        snapshot("welcome")
        makeKey(named: "Warm-up quiz", snapshot: "3-key")

        app.buttons["Check a Paper"].tap()
        photograph()
        XCTAssertEqual((app.textViews["Text to check"].value as? String)?.hasPrefix("1. 7\n2. 60\n"), true, "a space after each number")
        snapshot("4-look-over")
        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Allow"].waitForExistence(timeout: 10))
        app.buttons["Allow"].tap()
        XCTAssertTrue(app.navigationBars["Paper 1"].waitForExistence(timeout: 20))
        XCTAssertTrue(text(containing: "70%").waitForExistence(timeout: 5), "three right and one partly right, of five")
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
        XCTAssertTrue(text(containing: "1 of 5 checks left").waitForExistence(timeout: 10))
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

        launch(checksUsed: 5)
        makeKey(named: "Warm-up quiz")
        app.buttons["Check a Paper"].tap()
        photograph()
        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Allow"].waitForExistence(timeout: 10))
        app.buttons["Allow"].tap()

        let trial = app.buttons["Start Free Trial"]
        XCTAssertTrue(trial.waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["7 days free, then $39.99 a year"].exists)
        XCTAssertTrue(app.buttons["Restore Purchases"].exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Yearly' AND label CONTAINS 'Save 52%'")).firstMatch.exists)
        snapshot("6-plus")
        // The monthly plan has no trial, and never says it does.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Monthly'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Subscribe"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["$6.99 a month"].exists)
        XCTAssertFalse(app.staticTexts["7 days free, then $39.99 a year"].exists)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Yearly'")).firstMatch.tap()
        trial.tap()
        // The paper that ran into the limit is checked without starting over.
        XCTAssertTrue(app.navigationBars["Paper 1"].waitForExistence(timeout: 30))
    }
}

/// The offer comes once, after the first paper, and closing it costs nothing.
final class OfferTests: AppTestCase {
    func testTheOfferAfterTheFirstPaper() {
        launch(checksUsed: 0, "-offeredPlus", "NO")
        makeKey(named: "Warm-up quiz")
        app.buttons["Check a Paper"].tap()
        photograph()
        app.buttons["Check This Paper"].tap()
        XCTAssertTrue(app.buttons["Allow"].waitForExistence(timeout: 10))
        app.buttons["Allow"].tap()
        XCTAssertTrue(app.navigationBars["Paper 1"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["Restore Purchases"].exists, "the marks come first")
        goBack()
        XCTAssertTrue(app.buttons["Restore Purchases"].waitForExistence(timeout: 10))
        XCTAssertTrue(text(containing: "you can check 5 papers a month").exists, "what stays free is said")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Check a Paper"].waitForExistence(timeout: 10))
    }
}

/// Run by itself after CI switches the simulator to dark mode: it ignores a test that asks.
final class DarkModeLargeTextTests: AppTestCase {
    func testCheckingAPaper() {
        launch(checksUsed: 0, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL", "-offeredPlus", "NO")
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
        goBack()
        XCTAssertTrue(app.buttons["Restore Purchases"].waitForExistence(timeout: 10))
        snapshot("dark-plus")
        app.swipeUp()
        snapshot("dark-plus-plans")
    }
}

/// What both share.
class AppTestCase: XCTestCase {
    let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    func launch(checksUsed: Int, _ arguments: String...) {
        app.launchEnvironment["GRADER_DEMO_CHECKS_USED"] = String(checksUsed)
        // Later arguments win, so a test about the offer can ask for it.
        app.launchArguments = ["-offeredPlus", "YES", "-askedForReview", "YES"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons["New Answer Key"].waitForExistence(timeout: 20))
    }

    func makeKey(named name: String, snapshot picture: String? = nil) {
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
    func photograph() {
        let photo = app.buttons["Choose photos"]
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        photo.tap()
        XCTAssertTrue(text(containing: "Reading the page").waitForNonExistence(timeout: 60))
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        XCTAssertFalse(text(containing: "No text was found").exists)
        XCTAssertFalse(text(containing: "couldn't be read").exists)
    }

    func setFirstMark(_ mark: String) {
        app.buttons["Mark for question 1"].tap()
        // By label: app.buttons[mark] would also find the marks already on the page, by their value.
        let choice = app.buttons.matching(NSPredicate(format: "label == %@", mark)).firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
    }

    func text(containing words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    func goBack() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    func scrollTo(_ element: XCUIElement) {
        // Down the margin, so the drag can't land in a text box, and without a fling that
        // could carry a row past the screen.
        for _ in 0..<14 where !(element.exists && element.isHittable) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.7)).press(
                forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.4)),
                withVelocity: .default, thenHoldForDuration: 0.1
            )
        }
        XCTAssertTrue(element.exists && element.isHittable, "couldn't reach \(element)")
    }

    /// Saves the screen once animations settle.
    func snapshot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
