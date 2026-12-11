import CryptoKit
import Foundation
import Network
import Security

enum BridgeError: LocalizedError {
    case invalidPairing, keychain, invalidClip, unavailable, localNetworkDenied, timedOut, invalidResponse, invalidTranscript, cleanupUnavailable, refused(Int)

    var errorDescription: String? {
        switch self {
        case .invalidPairing: return String(localized: "Paste the full pairing link from the laptop bridge.")
        case .keychain: return String(localized: "Handy couldn’t update the saved pairing. Unlock this device and try again.")
        case .invalidClip: return String(localized: "Record a clip of up to 60 seconds.")
        case .invalidTranscript: return String(localized: "The transcript is empty or too long to clean up.")
        case .cleanupUnavailable: return String(localized: "Update the Handy bridge and start it with a local cleanup model.")
        case .unavailable: return String(localized: "Check that the bridge is running and pair again if it restarted.")
        case .localNetworkDenied: return String(localized: "Allow Handy to access the Local Network in iPhone Settings, then try again.")
        case .timedOut: return String(localized: "The laptop took too long to respond.")
        case .invalidResponse: return String(localized: "The laptop returned an unreadable transcript.")
        case .refused(401): return String(localized: "Pair again using the link on your laptop.")
        case .refused(422): return String(localized: "No speech detected. Try recording again.")
        case .refused(429), .refused(503): return String(localized: "The laptop is busy. Try again shortly.")
        case .refused: return String(localized: "The laptop couldn’t transcribe this recording.")
        }
    }
}

struct LaptopPairing: Sendable {
    fileprivate let host: String
    fileprivate let port: UInt16
    fileprivate let pin: String
    fileprivate let token: String
    var displayAddress: String { "\(host):\(port)" }
    fileprivate var link: String { "handy://\(displayAddress)/#\(pin).\(token)" }

    init(_ raw: String) throws {
        let link = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard link.utf8.count <= 1024, link.hasPrefix("handy://") else { throw BridgeError.invalidPairing }
        let halves = link.dropFirst("handy://".count).components(separatedBy: "/#")
        guard halves.count == 2 else { throw BridgeError.invalidPairing }
        let address = halves[0].split(separator: ":", omittingEmptySubsequences: false)
        let credentials = halves[1].split(separator: ".", omittingEmptySubsequences: false)
        guard address.count == 2, credentials.count == 2,
              let port = UInt16(address[1]), port > 0, String(port) == address[1],
              credentials[0].count == 64, credentials[0].allSatisfy({ $0.isASCII && $0.isHexDigit }),
              credentials[1].count == 43, credentials[1].allSatisfy({ Self.alphanumeric($0) || $0 == "-" || $0 == "_" })
        else { throw BridgeError.invalidPairing }

        let host = String(address[0])
        let name = host.hasSuffix(".") ? host.dropLast() : host[...]
        let labels = name.split(separator: ".", omittingEmptySubsequences: false)
        guard !name.isEmpty, host.utf8.count <= 253, labels.allSatisfy({ label in
            guard let first = label.first, let last = label.last else { return false }
            return label.count <= 63 && Self.alphanumeric(first) && Self.alphanumeric(last)
                && label.allSatisfy { Self.alphanumeric($0) || $0 == "-" }
        }) else { throw BridgeError.invalidPairing }
        self.host = host
        self.port = port
        self.pin = credentials[0].lowercased()
        self.token = String(credentials[1])
    }

    private static func alphanumeric(_ c: Character) -> Bool {
        c.isASCII && (c.isLetter || c.isNumber)
    }
}

enum PairingStore {
    private static var item: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "HandyPhone.LaptopPairing", kSecAttrAccount as String: "paired-laptop"]
    }

    static func load() -> LaptopPairing? {
        var query = item
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, let link = String(data: data, encoding: .utf8) else { return nil }
        return try? LaptopPairing(link)
    }

    static func save(_ pairing: LaptopPairing) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: Data(pairing.link.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let entry = item.merging(attributes) { _, new in new }
        var status = SecItemAdd(entry as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(item as CFDictionary, attributes as CFDictionary)
        }
        guard status == errSecSuccess else { throw BridgeError.keychain }
    }

    static func forget() throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw BridgeError.keychain }
    }
}

enum BridgeClient {
    static func transcribe(wav: Data, pairing: LaptopPairing) async throws -> String {
        try Task.checkCancellation()
        guard wav.count > 44, wav.count <= 60 * 16_000 * 2 + 4096 else { throw BridgeError.invalidClip }
        return try await post(wav, operation: .transcribe, pairing: pairing)
    }

    static func cleanUp(_ text: String, locale: Locale = .current, pairing: LaptopPairing) async throws -> String {
        try Task.checkCancellation()
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, text.utf8.count <= 8192
        else { throw BridgeError.invalidTranscript }
        let language = locale.language.languageCode?.identifier ?? "und"
        let body = try JSONEncoder().encode(["text": text, "language": language])
        do {
            return try await post(body, operation: .cleanup, pairing: pairing)
        } catch BridgeError.refused(404) {
            throw BridgeError.cleanupUnavailable
        } catch BridgeError.refused(501) {
            throw BridgeError.cleanupUnavailable
        }
    }

    private static func post(_ body: Data, operation: BridgeOperation, pairing: LaptopPairing) async throws -> String {
        let upload = BridgeUpload(pairing, operation: operation)
        return try await withTaskCancellationHandler {
            try await upload.run(body)
        } onCancel: {
            upload.cancel()
        }
    }
}

// The bridge always closes a single, fixed-length JSON response after each POST.
enum BridgeResponse {
    static let maxBytes = 72 * 1024

    static func transcript(_ data: Data, atEnd: Bool = true) throws -> String? {
        guard data.count <= maxBytes else { throw BridgeError.invalidResponse }
        guard let separator = data.range(of: Data("\r\n\r\n".utf8)) else {
            if !atEnd && data.count <= 8192 { return nil }
            throw BridgeError.invalidResponse
        }
        guard separator.lowerBound <= 8192,
              let header = String(data: data[..<separator.lowerBound], encoding: .utf8)
        else { throw BridgeError.invalidResponse }
        let lines = header.components(separatedBy: "\r\n")
        let status = lines[0].split(separator: " ")
        guard status.count >= 2, ["HTTP/1.0", "HTTP/1.1"].contains(String(status[0])),
              let code = Int(status[1]) else { throw BridgeError.invalidResponse }
        guard code == 200 else { throw BridgeError.refused(code) }
        let lengths = lines.dropFirst().compactMap { line -> String? in
            let field = line.split(separator: ":", maxSplits: 1)
            guard field.count == 2, field[0].lowercased() == "content-length" else { return nil }
            return field[1].trimmingCharacters(in: .whitespaces)
        }
        let body = data[separator.upperBound...]
        struct Reply: Decodable { let text: String }
        guard lengths.count == 1, let length = Int(lengths[0]), (0...64 * 1024).contains(length)
        else { throw BridgeError.invalidResponse }
        if !atEnd && body.count < length { return nil }
        guard body.count == length,
              let reply = try? JSONDecoder().decode(Reply.self, from: body)
        else { throw BridgeError.invalidResponse }
        let text = reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw BridgeError.invalidResponse }
        return text
    }
}

private enum BridgeOperation: String {
    case transcribe, cleanup

    var contentType: String {
        switch self {
        case .transcribe: return "audio/wav"
        case .cleanup: return "application/json"
        }
    }
}

// All mutable state and network callbacks run on this request's serial queue.
private final class BridgeUpload: @unchecked Sendable {
    private let queue = DispatchQueue(label: "HandyPhone.BridgeUpload")
    private let connection: NWConnection
    private let pairing: LaptopPairing
    private let operation: BridgeOperation
    private var continuation: CheckedContinuation<String, Error>?
    private var timer: DispatchSourceTimer?
    private var cancelled = false
    private var response = Data()

    init(_ pairing: LaptopPairing, operation: BridgeOperation) {
        self.operation = operation
        self.pairing = pairing
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_set_tls_resumption_enabled(options, false)
        sec_protocol_options_set_peer_authentication_required(options, true)
        sec_protocol_options_set_verify_block(options, { _, trust, complete in
            let peer = sec_trust_copy_ref(trust).takeRetainedValue()
            guard let chain = SecTrustCopyCertificateChain(peer) as? [SecCertificate],
                  let leaf = chain.first else { complete(false); return }
            let digest = SHA256.hash(data: SecCertificateCopyData(leaf) as Data)
            complete(digest.map { String(format: "%02x", $0) }.joined() == pairing.pin)
        }, queue)
        let parameters = NWParameters(tls: tls, tcp: NWProtocolTCP.Options())
        parameters.allowFastOpen = false
        parameters.preferNoProxies = true
        connection = NWConnection(host: NWEndpoint.Host(pairing.host),
                                  port: NWEndpoint.Port(integerLiteral: pairing.port), using: parameters)
    }

    func run(_ body: Data) async throws -> String {
        try await withCheckedThrowingContinuation { result in
            queue.async {
                guard !self.cancelled else { result.resume(throwing: CancellationError()); return }
                self.continuation = result
                let timer = DispatchSource.makeTimerSource(queue: self.queue)
                self.timer = timer
                timer.schedule(deadline: .now() + 12)
                timer.setEventHandler {
                    let denied = self.connection.currentPath?.unsatisfiedReason == .localNetworkDenied
                    self.finish(.failure(denied ? BridgeError.localNetworkDenied : BridgeError.timedOut))
                }
                timer.activate()
                self.connection.stateUpdateHandler = { state in
                    switch state {
                    case .ready:
                        timer.schedule(deadline: .now() + 145)
                        self.send(body)
                    case .failed, .waiting(.tls):
                        self.finish(.failure(BridgeError.unavailable))
                    default: break
                    }
                }
                self.connection.start(queue: self.queue)
            }
        }
    }

    func cancel() {
        queue.async {
            self.cancelled = true
            self.finish(.failure(CancellationError()))
        }
    }

    private func send(_ body: Data) {
        guard continuation != nil else { return }
        // NWConnection becomes ready only after the pinned TLS handshake succeeds.
        let headers = ["POST /v1/\(operation.rawValue) HTTP/1.1", "Host: \(pairing.displayAddress)",
                       "Authorization: Bearer \(pairing.token)", "Content-Type: \(operation.contentType)",
                       "Content-Length: \(body.count)", "Connection: close", "", ""]
        var request = Data(headers.joined(separator: "\r\n").utf8)
        request.append(body)
        connection.send(content: request, completion: .contentProcessed { error in
            if error != nil { self.finish(.failure(BridgeError.unavailable)) }
            else { self.receive() }
        })
    }

    private func receive() {
        guard continuation != nil else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { chunk, _, done, error in
            if let chunk { self.response.append(chunk) }
            do {
                if let text = try BridgeResponse.transcript(self.response, atEnd: done) {
                    self.finish(.success(text))
                } else if error != nil {
                    self.finish(.failure(BridgeError.unavailable))
                } else {
                    self.receive()
                }
            } catch {
                self.finish(.failure(error))
            }
        }
    }

    private func finish(_ result: Result<String, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        timer?.cancel()
        timer = nil
        connection.stateUpdateHandler = nil
        connection.cancel()
        continuation.resume(with: result)
    }
}
