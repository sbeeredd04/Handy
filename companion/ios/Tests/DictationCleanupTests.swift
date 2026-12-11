import UIKit
import XCTest
@testable import HandyPhone

final class DictationCleanupTests: XCTestCase {
    @MainActor
    func testOriginalAndCleanedVersionsRemainAvailable() async throws {
        let model = DictationModel()
        let cleanup = try XCTUnwrap(model.presentTranscript("we meet thursday", cleanUp: true, pairing: nil) { text, laptop in
            XCTAssertEqual(text, "we meet thursday")
            XCTAssertNil(laptop)
            return "We meet Thursday."
        })
        XCTAssertEqual(model.phase, .cleaning)
        XCTAssertEqual(model.transcript, "we meet thursday")
        await cleanup.value
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(model.transcript, "We meet Thursday.")
        model.selectVersion(.original)
        XCTAssertEqual(model.transcript, "we meet thursday")
        model.selectVersion(.cleaned)
        XCTAssertEqual(model.transcript, "We meet Thursday.")
        model.clearTranscript()
        XCTAssertTrue(model.transcript.isEmpty)
        XCTAssertTrue(model.originalTranscript.isEmpty)
        XCTAssertNil(model.cleanedTranscript)
    }

    @MainActor
    func testOptOutSkipsCleanupAndIdenticalOutputUsesOneVersion() async {
        let model = DictationModel()
        let skipped = model.presentTranscript("Hello.", cleanUp: false, pairing: nil) { _, _ in
            XCTFail("The cleanup provider should only run when enabled.")
            return ""
        }
        XCTAssertNil(skipped)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(model.transcript, "Hello.")

        await model.presentTranscript("Hello.", cleanUp: true, pairing: nil) { text, _ in text }?.value
        XCTAssertNil(model.cleanedTranscript)
        XCTAssertEqual(model.selectedVersion, .original)
        XCTAssertNil(model.message)
    }

    @MainActor
    func testMissingLaptopCleanupKeepsOriginalAndExplainsFailure() async throws {
        let pin = String(repeating: "f", count: 64)
        let token = String(repeating: "a", count: 43)
        let laptop = try LaptopPairing("handy://localhost:8765/#\(pin).\(token)")
        let model = DictationModel()
        await model.presentTranscript("keep this", cleanUp: true, pairing: laptop) { _, paired in
            XCTAssertEqual(paired?.displayAddress, laptop.displayAddress)
            throw BridgeError.cleanupUnavailable
        }?.value
        XCTAssertEqual(model.transcript, "keep this")
        XCTAssertEqual(model.phase, .idle)
        XCTAssertNil(model.cleanedTranscript)
        XCTAssertTrue(try XCTUnwrap(model.message).contains(BridgeError.cleanupUnavailable.localizedDescription))

        await model.presentTranscript("again", cleanUp: true, pairing: nil) { _, _ in "  " }?.value
        XCTAssertEqual(model.transcript, "again")
        XCTAssertNil(model.cleanedTranscript)
        XCTAssertNotNil(model.message)
    }

    @MainActor
    func testCancelBeforeCleanupStartsKeepsRawAndNeverCallsProvider() async {
        let model = DictationModel()
        let pending = model.presentTranscript("keep this", cleanUp: true, pairing: nil) { _, _ in
            XCTFail("Cancelled before the provider started.")
            return "wrong"
        }
        model.cancel()
        await pending?.value
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(model.transcript, "keep this")
        XCTAssertNil(model.cleanedTranscript)
    }

    @MainActor
    func testBackgroundAndNewResultIgnoreLateCleanup() async throws {
        let model = DictationModel()
        let started = expectation(description: "Cleanup provider received the original.")
        var reply: CheckedContinuation<String, Never>?
        let pending = try XCTUnwrap(model.presentTranscript("first", cleanUp: true, pairing: nil) { _, _ in
            await withCheckedContinuation { continuation in
                reply = continuation
                started.fulfill()
            }
        })
        await fulfillment(of: [started], timeout: 3)
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(model.transcript, "first")

        model.presentTranscript("newer", cleanUp: false, pairing: nil)
        try XCTUnwrap(reply).resume(returning: "Old callback")
        await pending.value
        XCTAssertEqual(model.transcript, "newer")
        XCTAssertNil(model.cleanedTranscript)
        XCTAssertNil(model.message)
    }
}
