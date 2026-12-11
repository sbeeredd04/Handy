import UIKit
import XCTest

final class CompanionUITests: XCTestCase {
    @MainActor
    func testCleanupPreferenceSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launch()
        let toggle = app.switches["cleanupToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 8))
        let before = toggle.value as? String
        toggle.tap()
        let selected = toggle.value as? String
        XCTAssertNotEqual(selected, before)
        app.terminate()
        app.launch()
        XCTAssertEqual(toggle.value as? String, selected)
        toggle.tap()
    }

    @MainActor
    func testKeyboardSetupAndExplicitLaptopPairing() async throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["keyboardHelp"].tap()
        XCTAssertTrue(app.navigationBars["Keyboard setup"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        app.buttons["My laptop"].tap()
        let forget = app.buttons["forgetLaptop"]
        if forget.exists { forget.tap() }
        XCTAssertFalse(app.buttons["startRecording"].isEnabled)

        #if targetEnvironment(simulator)
        app.buttons["scanPairing"].tap()
        let useLink = app.buttons["scannerUseLink"]
        if useLink.waitForExistence(timeout: 5) {
            useLink.tap()
        } else {
            app.buttons["cancelScan"].tap()
        }
        XCTAssertTrue(app.buttons["pastePairing"].exists)
        #endif

        let pin = String(repeating: "0", count: 64)
        let token = String(repeating: "A", count: 43)
        let link = try XCTUnwrap(URL(string: "handy://laptop.local:8443/#\(pin).\(token)"))
        // Complete dismissal of the scanner sheet before opening another system URL.
        XCTAssertTrue(app.buttons["scanPairing"].waitForExistence(timeout: 5))
        app.terminate()
        let delivered = await UIApplication.shared.open(link)
        XCTAssertTrue(delivered, "iOS could not open the registered Handy URL.")
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 8))
        XCTAssertTrue(alert.staticTexts["Pair with laptop?"].exists)
        alert.buttons["Cancel"].tap()
        XCTAssertFalse(forget.exists)

        let deliveredAgain = await UIApplication.shared.open(link)
        XCTAssertTrue(deliveredAgain)
        alert.buttons["Pair"].tap()
        XCTAssertTrue(app.staticTexts["pairedAddress"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["startRecording"].isEnabled)
        app.terminate()
        app.launch()
        XCTAssertTrue(forget.waitForExistence(timeout: 5))
        forget.tap()
        XCTAssertFalse(app.buttons["startRecording"].isEnabled)
        app.buttons["This iPhone"].tap()
        XCTAssertTrue(app.buttons["startRecording"].isEnabled)
    }
}
