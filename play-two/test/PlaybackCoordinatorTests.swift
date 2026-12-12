import AVFoundation
import Foundation
import XCTest
@testable import PlayTwo

/// Coordinator contract: lifecycle, decode-and-schedule, retransmit on a gap
/// (TASK-037).
///
/// Everything is injected. The packet source is a fake, so no UDP socket is
/// opened; the output is a real `AudioOutput` driven by a fake engine and
/// session, so no CoreAudio render thread or `AVAudioSession` is touched. The
/// payload-decryption seam returns the real 40-byte ALAC packet committed by
/// `ALACDecoderTests`, so the coordinator decodes with the production
/// `ALACDecoder.decode` and the expected PCM below is independent ground truth.
final class PlaybackCoordinatorTests: XCTestCase {

    /// REAL 40-byte ALAC packet from `afconvert`; provenance in
    /// `ALACDecoderTests`.
    private let alacFrameB64 = "AAASAAAAIAAAAAP//gAF//wAyf84B9H4MP//AABgc5+OQAHAAAIBwA=="

    /// Expected PCM for that packet: 16 signed 16-bit little-endian samples.
    private let expectedSamples: [Int16] = [
        0, 1, -1, 2, -2, 100, -100, 1000, -1000, 32767, -32768, 12345, -12345, 8192, -8192, 256,
    ]

    // MARK: - 1. start()/stop() drive both the receiver and the output

    func testStartAndStopDriveReceiverAndOutput() throws {
        let source = FakePacketSource()
        let engine = RecordingEngine()
        let session = FakeAudioSession()
        let output = AudioOutput(engine: engine, session: session)
        let coordinator = try makeCoordinator(source: source, output: output)

        XCTAssertEqual(coordinator.state, .idle)
        XCTAssertFalse(source.isStarted)
        XCTAssertFalse(output.isPlaying)

        try coordinator.start()

        XCTAssertEqual(coordinator.state, .running)
        XCTAssertTrue(source.isStarted, "the packet source is started")
        XCTAssertTrue(output.isPlaying, "the audio output is started")
        XCTAssertEqual(session.events, [.category("AVAudioSessionCategoryPlayback",
                                                  "AVAudioSessionModeDefault"),
                                        .active(true)])

        coordinator.stop()

        XCTAssertEqual(coordinator.state, .idle)
        XCTAssertFalse(source.isStarted, "the packet source is stopped")
        XCTAssertFalse(output.isPlaying, "the audio output is stopped")
    }

    // MARK: - 2. A packet is buffered, decrypted with the key, decoded, scheduled

    func testPacketIsBufferedDecodedAndScheduledWithThePayloadKey() throws {
        let source = FakePacketSource()
        let engine = RecordingEngine()
        let output = AudioOutput(engine: engine, session: FakeAudioSession())
        let buffer = AudioBuffer(depth: AudioBuffer.defaultDepth)
        let seam = RecordingSeam(frame: alacFrame())
        let key = try PayloadKey(bytes: Data(repeating: 0xA5, count: 32))
        let coordinator = PlaybackCoordinator(receiver: source,
                                              buffer: buffer,
                                              output: output,
                                              payloadKey: key,
                                              decryptPayload: seam.decrypt)
        try coordinator.start()

        let packet = makePacket(sequence: 100, payload: Data([0xAA, 0xBB]))
        source.emit(packet) // through the receiver's onPacket, not a direct call

        XCTAssertEqual(seam.keys, [key], "the seam received the coordinator's PayloadKey")
        XCTAssertEqual(seam.packets, [packet], "the seam received the whole RTP packet")
        XCTAssertEqual(engine.scheduledPCMCount, 1, "one decoded buffer is scheduled")
        XCTAssertEqual(engine.scheduledFrameLengths, [16], "the real ALAC fixture decoded")
        XCTAssertEqual(engine.scheduledSamples, [expectedSamples],
                       "scheduled PCM is the fixture's exact ground truth")
        XCTAssertEqual(buffer.underrunCount, 0)
        XCTAssertEqual(buffer.count, 0, "the packet entered and left the jitter buffer")

        coordinator.stop()
    }

    // MARK: - 3. One forward gap emits one retransmit request, packet still plays

    func testForwardGapEmitsOneRetransmitAndStillDeliversThePacket() throws {
        let source = FakePacketSource()
        let engine = RecordingEngine()
        let output = AudioOutput(engine: engine, session: FakeAudioSession())
        let buffer = AudioBuffer(depth: 8)
        let seam = RecordingSeam(frame: alacFrame())
        let retransmit = RetransmitRecorder()
        let key = try PayloadKey(bytes: Data(repeating: 0x5A, count: 32))
        let coordinator = PlaybackCoordinator(receiver: source,
                                              buffer: buffer,
                                              output: output,
                                              payloadKey: key,
                                              decryptPayload: seam.decrypt,
                                              sendRetransmit: retransmit.record)
        try coordinator.start()

        source.emit(makePacket(sequence: 100))
        source.emit(makePacket(sequence: 102)) // 101 is missing

        XCTAssertEqual(retransmit.requests,
                       [RetransmitRequest.make(missingSequence: 101)],
                       "exactly one request for the one missing sequence")
        XCTAssertEqual(engine.scheduledPCMCount, 2,
                       "the packet after the gap still reaches the output")
        XCTAssertEqual(buffer.underrunCount, 0,
                       "a recoverable in-window gap is not an underrun")
        XCTAssertEqual(buffer.count, 0)
        XCTAssertEqual(coordinator.state, .running)

        coordinator.stop()
    }

    // MARK: - 4. A throwing decryptor skips the packet, logs, schedules nothing

    func testThrowingDecryptorSkipsPacketLogsAndSchedulesNothing() throws {
        let source = FakePacketSource()
        let engine = RecordingEngine()
        let output = AudioOutput(engine: engine, session: FakeAudioSession())
        let buffer = AudioBuffer(depth: AudioBuffer.defaultDepth)
        let log = EventLog()
        let key = try PayloadKey(bytes: Data(repeating: 0x3C, count: 32))
        let coordinator = PlaybackCoordinator(receiver: source,
                                              buffer: buffer,
                                              output: output,
                                              payloadKey: key,
                                              decryptPayload: { _, _ in throw DecryptFailure.rejected },
                                              eventLog: log)
        try coordinator.start()

        source.emit(makePacket(sequence: 100))

        XCTAssertEqual(engine.scheduledPCMCount, 0,
                       "no PCM is scheduled for a packet the decryptor rejected")
        XCTAssertEqual(buffer.count, 0, "the rejected packet left the jitter buffer")
        XCTAssertEqual(buffer.underrunCount, 0)
        XCTAssertTrue(log.entries.contains { $0.message.contains("decrypt failure")
                                             && $0.message.contains("sequence 100") },
                      "the decryption failure is logged with the packet's sequence")
        XCTAssertEqual(coordinator.state, .running)

        coordinator.stop()
    }

    // MARK: - Helpers

    private func makeCoordinator(source: FakePacketSource,
                                 output: AudioOutput) throws -> PlaybackCoordinator {
        let seam = RecordingSeam(frame: alacFrame())
        let key = try PayloadKey(bytes: Data(repeating: 0x7E, count: 32))
        return PlaybackCoordinator(receiver: source,
                                   buffer: AudioBuffer(),
                                   output: output,
                                   payloadKey: key,
                                   decryptPayload: seam.decrypt)
    }

    private func alacFrame() -> Data {
        guard let data = Data(base64Encoded: alacFrameB64) else {
            fatalError("fixture base64 is invalid")
        }
        return data
    }

    private func makePacket(sequence: UInt16,
                            payload: Data = Data([0x00])) -> RTPPacket {
        RTPPacket(marker: false,
                  payloadType: 96,
                  sequenceNumber: sequence,
                  timestamp: UInt32(sequence) * 4096,
                  ssrc: 0x0102_0304,
                  payload: payload)
    }
}

/// Stands in for `RTPReceiver`; records lifecycle and replays packets through
/// the handler the coordinator installs, so no socket is opened.
private final class FakePacketSource: RTPPacketSource {
    var onPacket: ((RTPPacket) -> Void)?
    private(set) var isStarted = false

    func start() { isStarted = true }

    func stop() { isStarted = false }

    func emit(_ packet: RTPPacket) { onPacket?(packet) }
}

/// Records the packet and key the coordinator hands to the decrypt seam,
/// returning the committed ALAC fixture. This is a test fixture, not crypto.
private final class RecordingSeam {
    private let frame: Data
    private(set) var keys: [PayloadKey] = []
    private(set) var packets: [RTPPacket] = []

    init(frame: Data) {
        self.frame = frame
    }

    func decrypt(_ packet: RTPPacket, _ key: PayloadKey) throws -> Data {
        packets.append(packet)
        keys.append(key)
        return frame
    }
}

/// Error raised by the throwing fixture seam (criterion 3).
private enum DecryptFailure: Error, Equatable {
    case rejected
}

/// Records the bytes the coordinator asks to send to the sender.
private final class RetransmitRecorder {
    private(set) var requests: [Data] = []

    func record(_ request: Data) {
        requests.append(request)
    }
}

/// Captures scheduled PCM instead of starting CoreAudio. The completion
/// handler is deliberately never called, so assertions cannot race a render
/// thread (same approach as `AudioOutputTests`).
private final class RecordingEngine: AudioOutputEngine {
    private(set) var isRunning = false
    private(set) var preparedFormat: AVAudioFormat?
    private(set) var scheduledPCMCount = 0
    private(set) var scheduledFrameLengths: [AVAudioFrameCount] = []
    private(set) var scheduledSamples: [[Int16]] = []

    func prepare(format: AVAudioFormat) throws {
        preparedFormat = format
    }

    func start() throws {
        isRunning = true
    }

    func play() {}

    func stop() {
        isRunning = false
    }

    func scheduleBuffer(_ buffer: AVAudioPCMBuffer, completionHandler: @escaping () -> Void) {
        scheduledPCMCount += 1
        scheduledFrameLengths.append(buffer.frameLength)
        guard let channelData = buffer.floatChannelData else {
            scheduledSamples.append([])
            return
        }
        let samples = (0..<Int(buffer.frameLength)).map { frame -> Int16 in
            let sample = (channelData[0][frame] * 32_768).rounded()
            return Int16(clamping: Int(sample))
        }
        scheduledSamples.append(samples)
    }
}

/// Records the audio-session calls made by `AudioOutput`; touches no hardware.
private final class FakeAudioSession: AudioSessionConfiguring {
    enum Event: Equatable {
        case category(String, String)
        case active(Bool)
    }

    private(set) var events: [Event] = []

    func setCategory(_ category: AVAudioSession.Category, mode: AVAudioSession.Mode) throws {
        events.append(.category(category.rawValue, mode.rawValue))
    }

    func setActive(_ active: Bool) throws {
        events.append(.active(active))
    }
}
