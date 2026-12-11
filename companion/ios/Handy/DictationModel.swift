import AVFoundation
import Combine
import Speech
import UIKit

@MainActor
final class DictationModel: NSObject, ObservableObject, AVAudioRecorderDelegate {
    enum Phase { case idle, requesting, recording, transcribing, cleaning }
    enum TranscriptVersion { case original, cleaned }

    struct RecorderReading: Equatable {
        var elapsed: TimeInterval = 0
        var power: Float = -60
        var peak: Float = -60
    }

    @Published private(set) var recorderReading = RecorderReading()
    private var meterTask: Task<Void, Never>?

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var originalTranscript = ""
    @Published private(set) var cleanedTranscript: String?
    @Published private(set) var selectedVersion: TranscriptVersion = .original
    @Published private(set) var message: String?

    var transcript: String {
        selectedVersion == .cleaned ? cleanedTranscript ?? originalTranscript : originalTranscript
    }

    private var cleanUpAfterTranscription = false
    private var sessionID: UUID?
    private var pairing: LaptopPairing?
    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var audioSessionActive = false
    private var recognizer: SFSpeechRecognizer?
    private var speechTask: SFSpeechRecognitionTask?
    private var work: Task<Void, Never>?
    private var deadline: Task<Void, Never>?

    // Each process owns one private scratch directory. Clean up interrupted writes from the last run.
    private static var cleanedAbandonedRecordings = false

    private static func recordingDirectory() throws -> URL {
        let manager = FileManager.default
        let url = manager.temporaryDirectory.appendingPathComponent("HandyRecordings", isDirectory: true)
        if !cleanedAbandonedRecordings && manager.fileExists(atPath: url.path) {
            try manager.removeItem(at: url)
        }
        try manager.createDirectory(at: url, withIntermediateDirectories: true,
                                    attributes: [.protectionKey: FileProtectionType.complete])
        cleanedAbandonedRecordings = true
        return url
    }

    override init() {
        super.init()
        _ = try? Self.recordingDirectory()
        NotificationCenter.default.addObserver(self, selector: #selector(backgrounded),
                                               name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(interrupted(_:)),
                                               name: AVAudioSession.interruptionNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(mediaReset),
                                               name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    }

    func start(useLaptop: Bool, pairing: LaptopPairing?, cleanUp: Bool = false) {
        guard phase == .idle else { return }
        message = nil
        recorderReading = RecorderReading()
        if useLaptop && pairing == nil {
            message = String(localized: "Pair your laptop before recording.")
            return
        }
        if !useLaptop {
            guard let speech = SFSpeechRecognizer(locale: .current), speech.supportsOnDeviceRecognition else {
                message = String(localized: "On-device speech is unavailable for your current language. You can use your laptop instead.")
                return
            }
            recognizer = speech
        }
        let id = UUID()
        sessionID = id
        self.pairing = useLaptop ? pairing : nil
        cleanUpAfterTranscription = cleanUp
        phase = .requesting
        work = Task { [weak self] in
            guard await AVAudioApplication.requestRecordPermission() else {
                self?.fail(id, String(localized: "Allow microphone access for Handy in Settings."))
                return
            }
            guard self?.sessionID == id else { return }
            if !useLaptop {
                let permission = await withCheckedContinuation { continuation in
                    SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
                }
                guard self?.sessionID == id else { return }
                guard permission == .authorized else {
                    self?.fail(id, String(localized: "Allow Speech Recognition for Handy in Settings to dictate on this iPhone."))
                    return
                }
            }
            self?.beginRecording(id)
        }
    }

    private func beginRecording(_ id: UUID) {
        guard sessionID == id else { return }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true)
            audioSessionActive = true
            let url = try Self.recordingDirectory().appendingPathComponent(id.uuidString + ".wav")
            recordingURL = url
            let newRecorder = try AVAudioRecorder(url: url, settings: VoiceWAV.settings)
            recorder = newRecorder
            newRecorder.delegate = self
            newRecorder.isMeteringEnabled = true
            guard newRecorder.record(forDuration: VoiceWAV.maxDuration) else { throw DictationError.microphone }
            phase = .recording
            meterTask = Task { [weak self, weak newRecorder] in
                while !Task.isCancelled {
                    guard let self, let newRecorder, self.sessionID == id, self.phase == .recording else { return }
                    newRecorder.updateMeters()
                    let power = newRecorder.averagePower(forChannel: 0)
                    let peak = newRecorder.peakPower(forChannel: 0)
                    self.recorderReading = RecorderReading(
                        elapsed: min(VoiceWAV.maxDuration, max(self.recorderReading.elapsed, newRecorder.currentTime)),
                        power: power.isFinite ? max(-60, min(0, power)) : -60,
                        peak: peak.isFinite ? max(-60, min(0, peak)) : -60
                    )
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                }
            }
        } catch {
            fail(id, String(localized: "Couldn’t start the microphone. Check access and try again."))
        }
    }

    func finish() {
        guard phase == .recording, let id = sessionID, let url = recordingURL else { return }
        recorderReading.elapsed = min(VoiceWAV.maxDuration, max(recorderReading.elapsed, recorder?.currentTime ?? 0))
        phase = .transcribing
        stopMicrophone()
        setDeadline(id, message: String(localized: "Transcription timed out. Try again."))
        if let pairing {
            work = Task { [weak self] in
                do {
                    let data = try VoiceWAV.read(url)
                    let text = try await BridgeClient.transcribe(wav: data, pairing: pairing)
                    self?.accept(id, text: text)
                } catch {
                    self?.fail(id, error.localizedDescription)
                }
            }
        } else {
            guard let recognizer, recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else {
                fail(id, String(localized: "On-device speech is unavailable right now. Check the language installed on your iPhone."))
                return
            }
            let request = SFSpeechURLRecognitionRequest(url: url)
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = false
            request.addsPunctuation = cleanUpAfterTranscription
            request.taskHint = .dictation
            speechTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                if let result, result.isFinal {
                    let text = result.bestTranscription.formattedString
                    Task { @MainActor in self?.accept(id, text: text) }
                } else if error != nil {
                    Task { @MainActor in
                        self?.fail(id, String(localized: "On-device speech couldn’t transcribe this recording. Check your offline language and try again."))
                    }
                }
            }
        }
    }

    func selectVersion(_ version: TranscriptVersion) {
        guard version != .cleaned || cleanedTranscript != nil else { return }
        selectedVersion = version
    }

    func clearTranscript() {
        if phase == .cleaning { cancel() }
        originalTranscript = ""
        recorderReading = RecorderReading()
        cleanedTranscript = nil
        selectedVersion = .original
        message = nil
    }

    func cancel() {
        guard phase != .idle else { return }
        let cleaning = phase == .cleaning
        reset()
        recorderReading = RecorderReading()
        message = cleaning ? String(localized: "Cleanup cancelled. Your original transcript is ready.") : nil
    }

    private func accept(_ id: UUID, text: String) {
        guard id == sessionID, phase == .transcribing else { return }
        presentTranscript(text, cleanUp: cleanUpAfterTranscription, pairing: pairing)
    }

    // Release the recording as soon as recognition finishes. Text cleanup has its own
    // cancellable session so a late result can never replace a newer dictation.
    @discardableResult
    func presentTranscript(_ text: String, cleanUp: Bool, pairing: LaptopPairing?,
                           using clean: @escaping (String, LaptopPairing?) async throws -> String = cleanTranscript)
        -> Task<Void, Never>? {
        reset()
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            message = DictationError.noSpeech.localizedDescription
            return nil
        }
        originalTranscript = raw
        cleanedTranscript = nil
        selectedVersion = .original
        message = nil
        guard cleanUp else { return nil }

        let id = UUID()
        sessionID = id
        phase = .cleaning
        setDeadline(id, message: String(localized: "Cleanup timed out. Your original transcript is ready."))
        work = Task { [weak self] in
            guard !Task.isCancelled, self?.sessionID == id else { return }
            do {
                let result = try await clean(raw, pairing).trimmingCharacters(in: .whitespacesAndNewlines)
                guard let self, self.sessionID == id else { return }
                self.reset()
                if result.isEmpty {
                    self.message = String(localized: "Cleanup returned no text. Your original transcript is ready.")
                } else if result != raw {
                    self.cleanedTranscript = result
                    self.selectedVersion = .cleaned
                }
            } catch {
                guard let self, self.sessionID == id else { return }
                let explanation = pairing == nil
                    ? String(localized: "Cleanup on this iPhone couldn’t finish. Your original transcript is ready.")
                    : String(localized: "Laptop cleanup couldn’t finish. Your original transcript is ready.")
                self.fail(id, String(localized: "\(explanation) \(error.localizedDescription)"))
            }
        }
        return work
    }

    private nonisolated static func cleanTranscript(_ text: String, pairing: LaptopPairing?) async throws -> String {
        if let pairing { return try await BridgeClient.cleanUp(text, pairing: pairing) }
        return try await TranscriptCleanup.clean(text)
    }

    private func setDeadline(_ id: UUID, message: String) {
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(150)) } catch { return }
            self?.fail(id, message)
        }
    }

    private func fail(_ id: UUID, _ explanation: String) {
        guard id == sessionID else { return }
        reset()
        recorderReading = RecorderReading()
        message = explanation
    }

    private func stopMicrophone() {
        meterTask?.cancel()
        meterTask = nil
        recorder?.delegate = nil
        recorder?.stop()
        recorder = nil
        if audioSessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionActive = false
        }
    }

    private func reset() {
        sessionID = nil
        work?.cancel()
        work = nil
        deadline?.cancel()
        deadline = nil
        stopMicrophone()
        speechTask?.cancel()
        speechTask = nil
        recognizer = nil
        if let recordingURL {
            try? FileManager.default.removeItem(at: recordingURL)
            self.recordingURL = nil
        }
        pairing = nil
        cleanUpAfterTranscription = false
        phase = .idle
    }

    nonisolated func audioRecorderDidFinishRecording(_ completed: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.recorder === completed, let id = self.sessionID else { return }
            if flag { self.finish() }
            else { self.fail(id, String(localized: "The recording was interrupted. Try again.")) }
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ failed: AVAudioRecorder, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.recorder === failed, let id = self.sessionID else { return }
            self.fail(id, String(localized: "Couldn’t finish recording audio. Try again."))
        }
    }

    @objc private func backgrounded() { cancel() }

    @objc nonisolated private func interrupted(_ notification: Notification) {
        guard let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              type == AVAudioSession.InterruptionType.began.rawValue else { return }
        Task { @MainActor [weak self] in
            guard let self, self.phase == .recording, let id = self.sessionID else { return }
            self.fail(id, String(localized: "The recording was interrupted. Try again."))
        }
    }

    @objc nonisolated private func mediaReset() {
        Task { @MainActor [weak self] in
            guard let self, self.phase != .cleaning, let id = self.sessionID else { return }
            self.fail(id, String(localized: "Audio services restarted. Try again."))
        }
    }
}

enum DictationError: LocalizedError {
    case microphone, format, noSpeech

    var errorDescription: String? {
        switch self {
        case .microphone: return String(localized: "Couldn’t start the microphone.")
        case .format: return String(localized: "This recording has an unsupported audio format.")
        case .noSpeech: return String(localized: "No speech was detected. Try again.")
        }
    }
}

enum VoiceWAV {
    static let maxDuration: TimeInterval = 60
    static let sampleRate: Double = 16_000
    static let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM, AVNumberOfChannelsKey: 1, AVSampleRateKey: sampleRate,
        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false
    ]

    /// Extract PCM from the recorder file so the bridge always receives the same bounded RIFF layout.
    static func read(_ url: URL) throws -> Data {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatInt16, interleaved: false)
        let format = file.processingFormat
        guard format.sampleRate == sampleRate, format.channelCount == 1 else { throw DictationError.format }
        let frames = AVAudioFrameCount(min(max(0, file.length), AVAudioFramePosition(sampleRate * maxDuration)))
        guard frames > 0 else { throw DictationError.noSpeech }
        guard let samples = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: min(frames, 4096)),
              let channel = samples.int16ChannelData?[0] else { throw DictationError.format }

        // iOS targets are little-endian. All multi-byte RIFF header fields are also little-endian.
        let bytes = UInt32(frames) * 2
        var data = Data(capacity: Int(bytes) + 44)
        func field<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        field(bytes + 36)
        data.append(contentsOf: "WAVEfmt ".utf8)
        field(UInt32(16))
        field(UInt16(1))
        field(UInt16(1))
        field(UInt32(sampleRate))
        field(UInt32(sampleRate) * 2)
        field(UInt16(2))
        field(UInt16(16))
        data.append(contentsOf: "data".utf8)
        field(bytes)
        var remaining = frames
        var hasSound = false
        while remaining > 0 {
            try file.read(into: samples, frameCount: min(samples.frameCapacity, remaining))
            let count = samples.frameLength
            guard count > 0, count <= remaining else { throw DictationError.format }
            let pcm = UnsafeBufferPointer(start: channel, count: Int(count))
            if !hasSound { hasSound = pcm.contains(where: { $0 != 0 }) }
            data.append(UnsafeRawPointer(channel).assumingMemoryBound(to: UInt8.self), count: Int(count) * 2)
            remaining -= count
        }
        guard hasSound else { throw DictationError.noSpeech }
        return data
    }
}
