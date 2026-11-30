import AVFoundation
import Foundation

/// The small part of `AVAudioEngine` this output needs. Injected so unit tests
/// can exercise the lifecycle without starting CoreAudio's render thread in a
/// headless simulator.
protocol AudioOutputEngine: AnyObject {
    var isRunning: Bool { get }
    func prepare(format: AVAudioFormat) throws
    func start() throws
    func play()
    func stop()
    func scheduleBuffer(_ buffer: AVAudioPCMBuffer, completionHandler: @escaping () -> Void)
}

/// The part of `AVAudioSession` this output changes. Injected for the same
/// reason as the engine: the real singleton talks to the audio hardware.
protocol AudioSessionConfiguring: AnyObject {
    func setCategory(_ category: AVAudioSession.Category, mode: AVAudioSession.Mode) throws
    func setActive(_ active: Bool) throws
}

/// Production session: playback on the phone's own speaker, no route override.
final class SystemAudioSession: AudioSessionConfiguring {
    func setCategory(_ category: AVAudioSession.Category, mode: AVAudioSession.Mode) throws {
        try AVAudioSession.sharedInstance().setCategory(category, mode: mode)
    }

    func setActive(_ active: Bool) throws {
        try AVAudioSession.sharedInstance().setActive(active)
    }
}

/// Production engine. Created on `prepare`, never in the output's `init`.
final class CoreAudioOutputEngine: AudioOutputEngine {
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?

    var isRunning: Bool { engine?.isRunning ?? false }

    func prepare(format: AVAudioFormat) throws {
        guard engine == nil else { return }
        let newEngine = AVAudioEngine()
        let newPlayer = AVAudioPlayerNode()
        newEngine.attach(newPlayer)
        // The player node accepts float PCM; decoded int16 is converted before
        // it reaches this point.
        newEngine.connect(newPlayer, to: newEngine.mainMixerNode, format: format)
        engine = newEngine
        player = newPlayer
    }

    func start() throws {
        guard let engine = engine, !engine.isRunning else { return }
        try engine.start()
    }

    func play() {
        player?.play()
    }

    func stop() {
        player?.stop()
        engine?.stop()
    }

    func scheduleBuffer(_ buffer: AVAudioPCMBuffer, completionHandler: @escaping () -> Void) {
        player?.scheduleBuffer(buffer, completionHandler: completionHandler)
    }
}

/// Plays decoded PCM through the phone's own speaker (TASK-035).
///
/// The session is configured for playback with the default mode; no Bluetooth
/// route is selected here (that belongs to increment 4). The engine lifecycle
/// is explicit: nothing is started in `init`, and `start()` must be called
/// before ``schedule(_:)``. Callers pass 16-bit little-endian mono PCM — the
/// output of `ALACDecoder` at the fixed AirPlay stream rate — which is
/// converted to the player node's float format before it is scheduled.
final class AudioOutput {

    /// Errors raised when a caller hands the output unsuitable PCM.
    enum Error: Swift.Error {
        /// The buffer contained no samples.
        case emptyPCM
        /// The byte count was not a whole number of PCM frames.
        case misalignedPCM
        /// `schedule` was called before `start()` (or after `stop()`).
        case notStarted
        /// An `AVAudioPCMBuffer` could not be allocated for the sample count.
        case bufferAllocationFailed
    }

    /// Player-node format: mono 44.1 kHz float32, which CoreAudio accepts.
    static let defaultFormat = AVAudioFormat(
        standardFormatWithSampleRate: 44100,
        channels: 1
    )!

    /// One decoded ALAC sample: signed 16-bit little-endian, mono.
    private static let decodedBytesPerFrame = 2

    /// True between `start()` and `stop()`; never set by `init`.
    var isPlaying: Bool {
        lock.lock()
        defer { lock.unlock() }
        return playing
    }

    /// Buffers handed to the engine whose completion handler has not run yet.
    var queuedCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return queued
    }

    private let format: AVAudioFormat
    private let engine: AudioOutputEngine
    private let session: AudioSessionConfiguring
    private let lock = NSLock()

    private var playing = false
    private var queued = 0
    /// Bumped on every start/stop so callbacks from an earlier run are ignored.
    private var generation: UInt64 = 0

    /// Production entry point. The hardware-backed engine and shared audio
    /// session are created only here, never as default values of the injectable
    /// initializer below: in a headless simulator, constructing an
    /// `AVAudioEngine` and connecting its buses raises -10868 (TASK-035 rework).
    convenience init() {
        self.init(format: AudioOutput.defaultFormat,
                  engine: CoreAudioOutputEngine(),
                  session: SystemAudioSession())
    }

    /// Designated initializer for dependency injection. Both collaborators
    /// must be supplied explicitly, so a test can construct an output without
    /// touching CoreAudio or `AVAudioSession`.
    init(format: AVAudioFormat = AudioOutput.defaultFormat,
         engine: AudioOutputEngine,
         session: AudioSessionConfiguring) {
        precondition(format.commonFormat == .pcmFormatFloat32,
                     "AudioOutput needs a float PCM engine format")
        self.format = format
        self.engine = engine
        self.session = session
    }

    deinit {
        stop()
    }

    /// Configures the shared session and starts the engine and player node.
    /// A session or engine failure is propagated to the caller.
    func start() throws {
        lock.lock()
        let alreadyPlaying = playing
        lock.unlock()
        guard !alreadyPlaying else { return }

        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            try engine.prepare(format: format)
            try engine.start()
        } catch {
            try? session.setActive(false)
            throw error
        }
        engine.play()

        lock.lock()
        playing = true
        queued = 0
        generation &+= 1
        lock.unlock()
    }

    /// Copies one decoded PCM buffer into the engine's schedule.
    ///
    /// - Throws ``Error/emptyPCM``, ``Error/misalignedPCM``,
    ///   ``Error/notStarted`` or ``Error/bufferAllocationFailed``.
    func schedule(_ pcm: Data) throws {
        guard !pcm.isEmpty else { throw Error.emptyPCM }

        guard pcm.count % AudioOutput.decodedBytesPerFrame == 0 else {
            throw Error.misalignedPCM
        }
        let frames = pcm.count / AudioOutput.decodedBytesPerFrame
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                            frameCapacity: AVAudioFrameCount(frames)),
              let channelData = buffer.floatChannelData else {
            throw Error.bufferAllocationFailed
        }
        buffer.frameLength = AVAudioFrameCount(frames)
        try pcm.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { throw Error.bufferAllocationFailed }
            let samples = base.assumingMemoryBound(to: Int16.self)
            for frame in 0..<frames {
                channelData[0][frame] = Float(samples[frame]) / 32_768
            }
        }

        lock.lock()
        guard playing else {
            lock.unlock()
            throw Error.notStarted
        }
        let token = generation
        queued += 1
        lock.unlock()

        engine.scheduleBuffer(buffer) { [weak self] in
            guard let self = self else { return }
            self.lock.lock()
            defer { self.lock.unlock() }
            guard token == self.generation, self.queued > 0 else { return }
            self.queued -= 1
        }
    }

    /// Stops playback, deactivates the session and discards pending buffers.
    func stop() {
        lock.lock()
        let wasPlaying = playing
        lock.unlock()

        engine.stop()
        if wasPlaying { try? session.setActive(false) }

        lock.lock()
        playing = false
        queued = 0
        generation &+= 1
        lock.unlock()
    }
}
