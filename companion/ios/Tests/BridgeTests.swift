import Foundation
import XCTest
@testable import HandyPhone

final class BridgeTests: XCTestCase {
    private let pin = String(repeating: "a", count: 64)
    private let token = String(repeating: "Z", count: 43)

    func testPairingAcceptsBridgeLinkAndDisplaysOnlyItsAddress() throws {
        let pairing = try LaptopPairing(" \nhandy://laptop.local:8765/#\(pin.uppercased()).\(token)\n")
        XCTAssertEqual(pairing.displayAddress, "laptop.local:8765")
    }

    func testPairingRejectsMalformedDestinationsAndCredentials() {
        for destination in ["https://laptop:8765/", "handy://user@laptop:8765/", "handy://laptop:0/",
                            "handy://laptop:65536/", "handy://laptop:/", "handy://laptop:8765/other",
                            "handy://laptop:8765/?q", "handy://a..b:8765/", "handy://%61:8765/"] {
            XCTAssertThrowsError(try LaptopPairing("\(destination)#\(pin).\(token)"))
        }
        XCTAssertThrowsError(try LaptopPairing("handy://laptop:8765/#\(pin.dropLast()).\(token)"))
        XCTAssertThrowsError(try LaptopPairing("handy://laptop:8765/#\(pin).\(token.dropLast())!"))
    }

    func testResponseRequiresCompleteBoundedTranscriptAndRejectsRedirects() throws {
        func response(_ status: String, _ fields: String, _ body: String) -> Data {
            Data("HTTP/1.0 \(status)\r\n\(fields)\r\n\r\n\(body)".utf8)
        }
        let body = #"{"text":"  hello 🌏 "}"#
        let length = "Content-Length: \(body.utf8.count)"
        XCTAssertEqual(try BridgeResponse.transcript(response("200 OK", length, body)), "hello 🌏")
        XCTAssertThrowsError(try BridgeResponse.transcript(response("200 OK", length, String(body.dropLast()))))
        XCTAssertThrowsError(try BridgeResponse.transcript(response("200 OK", "\(length)\r\n\(length)", body)))
        XCTAssertThrowsError(try BridgeResponse.transcript(response("307 Temporary Redirect",
                                                                     "Location: https://elsewhere.invalid", ""))) { error in
            guard case BridgeError.refused(307) = error else { return XCTFail("Expected a redirect rejection") }
        }
        XCTAssertThrowsError(try BridgeResponse.transcript(Data(repeating: 0, count: BridgeResponse.maxBytes + 1)))
    }

    func testCancelledTaskAndEmptyClipNeverOpenAConnection() async throws {
        let pairing = try LaptopPairing("handy://localhost:1/#\(pin).\(token)")
        do {
            _ = try await BridgeClient.transcribe(wav: Data(), pairing: pairing)
            XCTFail("Empty audio should fail")
        } catch BridgeError.invalidClip {}
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await BridgeClient.transcribe(wav: Data(repeating: 0, count: 48), pairing: pairing)
        }
        do {
            _ = try await cancelled.value
            XCTFail("Cancelled upload should fail")
        } catch is CancellationError {}
    }

    func testCleanupRejectsInvalidInputBeforeConnecting() async throws {
        let pairing = try LaptopPairing("handy://localhost:1/#\(pin).\(token)")
        for input in ["   ", String(repeating: "🍎", count: 2049)] {
            do {
                _ = try await BridgeClient.cleanUp(input, pairing: pairing)
                XCTFail("Cleanup accepted an invalid transcript")
            } catch BridgeError.invalidTranscript {}
        }
    }

    #if targetEnvironment(simulator)
    func testLiveLaptopCleanup() async throws {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let folder = caches.appendingPathComponent("HandyBridgeVerification")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: folder.appendingPathComponent("cleanup").path),
                          "Live local language model not provisioned")
        let link = try String(contentsOf: folder.appendingPathComponent("pairing.txt"), encoding: .utf8)
        let text = try await BridgeClient.cleanUp("um please bring the blue notebook", locale: Locale(identifier: "en-US"),
                                                  pairing: LaptopPairing(link))
        XCTAssertTrue(text.lowercased().contains("blue notebook"))
        XCTAssertFalse(text.lowercased().hasPrefix("um"))
    }

    func testKeychainSaveReplaceAndForget() throws {
        let previous = PairingStore.load()
        defer {
            if let previous { try? PairingStore.save(previous) } else { try? PairingStore.forget() }
        }
        try PairingStore.save(LaptopPairing("handy://first.local:1/#\(pin).\(token)"))
        try PairingStore.save(LaptopPairing("handy://second.local:2/#\(pin).\(token)"))
        XCTAssertEqual(PairingStore.load()?.displayAddress, "second.local:2")
        try PairingStore.forget()
        XCTAssertNil(PairingStore.load())
        try PairingStore.forget()
    }

    // A verifier provisions these two files in a disposable simulator's app container.
    // Keep the short-lived real pairing out of the project, command line and test logs.
    func testLiveLaptopTranscriptionAndWrongPin() async throws {
        let fixture = try FileManager.default.url(for: .cachesDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: false)
            .appendingPathComponent("HandyBridgeVerification")
        let link = fixture.appendingPathComponent("pairing.txt")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: link.path), "Live bridge fixture not provisioned")
        let value = try String(contentsOf: link, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        let wav = try Data(contentsOf: fixture.appendingPathComponent("jfk.wav"))
        let pairing = try LaptopPairing(value)
        let transcript = try await BridgeClient.transcribe(wav: wav, pairing: pairing)
        XCTAssertTrue(transcript.lowercased().contains("country"))
        guard let hash = value.firstIndex(of: "#") else { return XCTFail("Invalid test fixture") }
        let first = value.index(after: hash)
        var wrong = value
        wrong.replaceSubrange(first...first, with: value[first] == "0" ? "1" : "0")
        do {
            _ = try await BridgeClient.transcribe(wav: wav, pairing: LaptopPairing(wrong))
            XCTFail("An unpaired certificate should fail during TLS")
        } catch BridgeError.unavailable {}
    }
    #endif
}
