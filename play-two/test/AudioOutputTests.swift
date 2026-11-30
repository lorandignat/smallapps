import AVFoundation
import Foundation
import XCTest
@testable import PlayTwo

/// Playback lifecycle and synthetic PCM scheduling (TASK-035).
///
/// No network, decryption, audible output or real audio hardware is involved:
/// the fixtures are zero-filled mono 16-bit buffers at the decoder's fixed
/// 44.1 kHz rate. Fakes prove the session/engine calls; the simulator cannot
/// prove sound, which stays a human observation on the iPhone.
final class AudioOutputTests: XCTestCase {

    func testFreshOutputIsIdleWithEmptyQueue() {
        let engine = FakeEngine()
        let session = FakeSession()
        let output = AudioOutput(engine: engine, session: session)

        XCTAssertFalse(output.isPlaying)
        XCTAssertEqual(output.queuedCount, 0)
        XCTAssertFalse(engine.isRunning)
        XCTAssertNil(engine.preparedFormat, "init must not set up a CoreAudio bus")
        XCTAssertTrue(session.events.isEmpty, "init must not touch the audio session")
    }

    func testStartSchedulesNonEmptyPCMWithoutError() throws {
        let engine = FakeEngine()
        let session = FakeSession()
        let output = AudioOutput(engine: engine, session: session)

        XCTAssertNoThrow(try output.start())
        XCTAssertTrue(output.isPlaying)
        XCTAssertEqual(session.events, [.category("AVAudioSessionCategoryPlayback",
                                                 "AVAudioSessionModeDefault"),
                                        .active(true)],
                       "playback category and default mode, no route override")

        XCTAssertNoThrow(try output.schedule(syntheticPCM()))
        XCTAssertGreaterThan(output.queuedCount, 0)
        XCTAssertEqual(engine.scheduledBufferCount, 1)
        XCTAssertEqual(engine.preparedFormat?.sampleRate, 44100)

        output.stop()
    }

    func testStopAfterSchedulingClearsPlayingAndQueue() throws {
        let engine = FakeEngine()
        let session = FakeSession()
        let output = AudioOutput(engine: engine, session: session)
        try output.start()
        try output.schedule(syntheticPCM())
        XCTAssertGreaterThan(output.queuedCount, 0)

        output.stop()

        XCTAssertFalse(output.isPlaying)
        XCTAssertEqual(output.queuedCount, 0)
        XCTAssertEqual(engine.scheduledBufferCount, 0, "stop discards pending buffers")
        XCTAssertEqual(session.events.last, FakeSession.Event.active(false),
                       "session is deactivated")
    }

    /// Two seconds of silence. The fake never calls the completion handler, so
    /// the queue assertion cannot race a render thread.
    private func syntheticPCM() -> Data {
        Data(repeating: 0, count: 44100 * 2)
    }
}

/// Records calls instead of starting CoreAudio; completions are held so the
/// queued count is deterministic.
private final class FakeEngine: AudioOutputEngine {
    private(set) var isRunning = false
    private(set) var preparedFormat: AVAudioFormat?
    private(set) var scheduledBufferCount = 0

    func prepare(format: AVAudioFormat) throws {
        preparedFormat = format
    }

    func start() throws {
        isRunning = true
    }

    func play() {}

    func stop() {
        isRunning = false
        scheduledBufferCount = 0
    }

    func scheduleBuffer(_ buffer: AVAudioPCMBuffer, completionHandler: @escaping () -> Void) {
        scheduledBufferCount += 1
    }
}

/// Records the session calls made by `start()` and `stop()`.
private final class FakeSession: AudioSessionConfiguring {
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
