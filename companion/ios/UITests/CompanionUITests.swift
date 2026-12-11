import XCTest

final class CompanionUITests: XCTestCase {
    @MainActor
    func testKeyboardSetupAndExplicitLaptopPairing() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["keyboardHelp"].tap()
        XCTAssertTrue(app.staticTexts["Enable Handy Keyboard"].exists)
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
        app.open(link)
        let alert = app.alerts["Pair with laptop?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 8))
        alert.buttons["Cancel"].tap()
        XCTAssertFalse(forget.exists)

        app.open(link)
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
