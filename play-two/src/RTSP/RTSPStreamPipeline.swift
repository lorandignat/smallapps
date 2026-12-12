import Foundation

/// The receive and playback chain for one AirPlay stream (FEAT-012).
///
/// A pipeline owns the production `RTPReceiver`, `AudioBuffer`, `AudioOutput`
/// and `PlaybackCoordinator`. Only its lifecycle is exposed: the router creates
/// it after a successful `SETUP`, starts it on `RECORD` and stops it on
/// `TEARDOWN`. TASK-060 supplies the real implementation.
protocol RTSPStreamPipeline: AnyObject {
    func start()
    func stop()
}

/// Builds a pipeline for one session from its payload key and the server's
/// data/control/timing ports.
typealias RTSPStreamPipelineFactory = (
    _ payloadKey: PayloadKey,
    _ serverDataPort: Int,
    _ serverControlPort: Int,
    _ timingPort: Int
) -> RTSPStreamPipeline

/// Lifecycle-only pipeline used until TASK-060 wires the real chain.
///
/// It deliberately owns nothing and opens no socket, so the router can be
/// exercised end to end without binding RTP ports or constructing an
/// `AVAudioEngine`.
final class NoOpRTSPStreamPipeline: RTSPStreamPipeline {
    func start() {}
    func stop() {}
}

/// Default factories. The no-op factory is the production placeholder until
/// TASK-060 replaces it; it must never open a socket or create an audio engine.
enum RTSPStreamPipelineFactoryDefaults {
    static let noOp: RTSPStreamPipelineFactory = { _, _, _, _ in
        NoOpRTSPStreamPipeline()
    }
}
