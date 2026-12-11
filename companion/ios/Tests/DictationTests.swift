import AVFoundation
import XCTest
@testable import HandyPhone

final class DictationTests: XCTestCase {
    private func recording(rate: Double = 16_000, frames: Int, sample: Int16) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        var settings = VoiceWAV.settings
        settings[AVSampleRateKey] = rate
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatInt16, interleaved: false)
        let count = AVAudioFrameCount(frames)
        let audio = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: count))
        audio.frameLength = count
        let channel = try XCTUnwrap(audio.int16ChannelData?[0])
        channel.update(repeating: sample, count: frames)
        try file.write(from: audio)
        return url
    }

    func testRecorderFileBecomesCanonicalLittleEndianMonoWave() throws {
        let url = try recording(frames: 2, sample: 0x1234)
        let wav = try VoiceWAV.read(url)
        let expected: [UInt8] = [
            82, 73, 70, 70, 40, 0, 0, 0, 87, 65, 86, 69, 102, 109, 116, 32,
            16, 0, 0, 0, 1, 0, 1, 0, 128, 62, 0, 0, 0, 125, 0, 0, 2, 0, 16, 0,
            100, 97, 116, 97, 4, 0, 0, 0, 0x34, 0x12, 0x34, 0x12
        ]
        XCTAssertEqual(Array(wav), expected)
    }

    func testRejectsSilenceAndUnexpectedSampleRate() throws {
        let silent = try recording(frames: 10, sample: 0)
        XCTAssertThrowsError(try VoiceWAV.read(silent))
        let wrongRate = try recording(rate: 48_000, frames: 10, sample: 1)
        XCTAssertThrowsError(try VoiceWAV.read(wrongRate))
    }

    func testDurationIsCappedInFrames() throws {
        let frames = 60 * 16_000
        let url = try recording(frames: frames + 10, sample: 1)
        XCTAssertEqual(try VoiceWAV.read(url).count, 44 + frames * 2)
    }

    @MainActor
    func testLaptopModeWithoutPairingLeavesRecorderIdle() {
        let model = DictationModel()
        model.start(useLaptop: true, pairing: nil)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertNotNil(model.message)
        XCTAssertTrue(model.transcript.isEmpty)
    }
}
