import XCTest

final class KeyboardInsertion: XCTestCase {
    func testEnableHandyKeyboardInSettings() {
        continueAfterFailure = false
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        // Use the same Settings controls as a user. The simulator starts in English.
        for label in ["General", "Keyboard"] {
            let item = settings.buttons[label].firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 5), "Missing Settings button: " + label)
            if !item.isHittable { settings.swipeUp() }
            item.tap()
        }
        let keyboards = settings.cells["KEYBOARDS"]
        XCTAssertTrue(keyboards.waitForExistence(timeout: 5))
        keyboards.tap()
        let installed = settings.cells["com.sbeeredd04.handy.phone.keyboard"]
        if !installed.exists {
            let add = settings.cells.matching(NSPredicate(format: "label BEGINSWITH[c] 'Add New Keyboard'")).firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 5))
            add.tap()
            let handy = settings.cells.matching(NSPredicate(format: "label CONTAINS[c] 'Handy'")).firstMatch
            XCTAssertTrue(handy.waitForExistence(timeout: 5))
            handy.tap()
            XCTAssertTrue(installed.waitForExistence(timeout: 5))
        }

    }

    func testSystemKeyboardInsertsIntoExternalEditor() {
        continueAfterFailure = false
        let editor = XCUIApplication(bundleIdentifier: "local.handy.verify.external-editor")
        editor.activate()
        let field = editor.textFields["verification.editor"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let insert = editor.buttons["keyboard.insert"]
        if !insert.exists && !editor.buttons["Next keyboard"].firstMatch.waitForExistence(timeout: 3) {
            field.tap()
        }
        for _ in 0..<5 {
            if insert.exists { break }
            let globe = editor.buttons["Next keyboard"].firstMatch
            XCTAssertTrue(globe.waitForExistence(timeout: 4), "The on-screen keyboard switcher is unavailable.")
            globe.tap()
            _ = insert.waitForExistence(timeout: 1)
        }
        XCTAssertTrue(insert.exists)
        XCTAssertTrue(insert.isEnabled, "The shipped extension could not read the staged handoff.")
        insert.tap()
        XCTAssertEqual(field.value as? String, "Handy keyboard verification.")
        let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screen.name = "Handy keyboard in the independent editor"
        screen.lifetime = .keepAlways
        add(screen)
    }
}
