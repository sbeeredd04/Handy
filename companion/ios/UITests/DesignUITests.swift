import XCTest

@MainActor
final class DesignUITests: XCTestCase {
    func testIdleRecorderHasAnAccessiblePrimaryActionAndSetup() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-handy.useLaptop", "NO"]
        app.launch()

        let record = app.buttons["startRecording"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        XCTAssertTrue(record.isEnabled && record.isHittable)
        XCTAssertGreaterThanOrEqual(record.frame.height, 44)
        XCTAssertFalse(record.label.isEmpty)
        XCTAssertFalse(app.buttons["finishRecording"].exists)
        XCTAssertFalse(app.buttons["sendToKeyboard"].exists)
        try app.performAccessibilityAudit(for: [.textClipped, .trait])
        attachScreenshot(of: app, named: "Idle recorder")

        let setup = app.buttons["keyboardHelp"]
        XCTAssertTrue(setup.isHittable)
        setup.tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(record.waitForExistence(timeout: 5))
    }

    func testRecordStaysReachableAtLargestAccessibilityTextSize() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-handy.useLaptop", "NO",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()

        let record = app.buttons["startRecording"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        XCTAssertTrue(record.isEnabled && record.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(record.frame))
        attachScreenshot(of: app, named: "Recorder at largest text size")

        let cleanup = app.switches["cleanupToggle"]
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<5 where !cleanup.isHittable {
            scroll.swipeUp()
        }
        XCTAssertTrue(cleanup.isHittable)
        XCTAssertTrue(record.isHittable)
    }

    func testPairingConfirmationNamesOnlyTheDestination() throws {
        let app = XCUIApplication()
        app.launch()
        let host = "design-check.local:8443"
        let pin = String(repeating: "0", count: 64)
        let token = String(repeating: "Q", count: 43)
        let url = try XCTUnwrap(URL(string: "handy://\(host)/#\(pin).\(token)"))
        app.open(url)
        let open = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Open"]
        if open.exists { open.tap() }

        let confirmation = app.alerts.firstMatch
        XCTAssertTrue(confirmation.waitForExistence(timeout: 6))
        let labels = confirmation.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        XCTAssertTrue(labels.contains(host))
        XCTAssertFalse(labels.contains(pin))
        XCTAssertFalse(labels.contains(token))
        XCTAssertTrue(confirmation.buttons["Pair"].isHittable)
        confirmation.buttons["Cancel"].tap()
        XCTAssertFalse(confirmation.exists)
    }

    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }
}
