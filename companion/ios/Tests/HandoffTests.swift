import XCTest
@testable import HandyPhone

final class HandoffTests: XCTestCase {
    func testLastSentTranscriptReplacesPreviousAndExpires() throws {
        let account = UUID().uuidString
        defer { try? TranscriptHandoff.clear(account: account) }
        let now = Date()
        try TranscriptHandoff.save("first", at: now, account: account)
        try TranscriptHandoff.save("next", at: now, account: account)
        XCTAssertEqual(TranscriptHandoff.latest(at: now, account: account)?.text, "next")
        XCTAssertNil(TranscriptHandoff.latest(at: now.addingTimeInterval(600), account: account))
        XCTAssertThrowsError(try TranscriptHandoff.save(" ", at: now, account: account))
        try TranscriptHandoff.clear(account: account)
        XCTAssertNil(TranscriptHandoff.latest(account: account))
    }

    #if targetEnvironment(simulator)
    func testStageExternalEditorFixture() throws {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let marker = caches.appendingPathComponent("HandyKeyboardVerification")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: marker.path), "External editor fixture not requested")
        try TranscriptHandoff.save("Handy keyboard verification.")
        try FileManager.default.removeItem(at: marker)
    }
    #endif
}
