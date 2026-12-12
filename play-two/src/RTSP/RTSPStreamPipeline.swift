import Foundation
import Network

/// The receive and playback chain for one AirPlay stream (FEAT-012).
///
/// A pipeline owns the production `RTPReceiver`, `AudioBuffer`, `AudioOutput`,
/// `PlaybackCoordinator` and the NTP timing responder. Only its lifecycle is
/// exposed: the router creates it after a successful `SETUP`, starts it on
/// `RECORD` and stops it on `TEARDOWN`. TASK-060 supplies the real
/// implementation.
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

/// Creates the timing responder for a pipeline's timing port (TASK-059).
///
/// Injected so a pipeline test never binds a socket; the default builds a real
/// ``NTPResponder``.
typealias NTPResponderFactory = (_ timingPort: Int) -> NTPResponding

enum NTPResponderFactoryDefaults {
    /// The live factory: a UDP responder on the session's timing port.
    ///
    /// The port comes from the client's `SETUP` transport header, so it is a
    /// valid `UInt16`; an impossible value falls back to an ephemeral port
    /// rather than trapping.
    static let live: NTPResponderFactory = { timingPort in
        let port = UInt16(exactly: timingPort).flatMap { NWEndpoint.Port(rawValue: $0) } ?? .any
        return NTPResponder(port: port)
    }
}

/// Lifecycle-only pipeline used until TASK-060 wires the real chain.
///
/// It deliberately owns nothing and opens no socket, so the router can be
/// exercised end to end without binding RTP ports, a timing socket or
/// constructing an `AVAudioEngine`.
final class NoOpRTSPStreamPipeline: RTSPStreamPipeline {
    func start() {}
    func stop() {}
}

/// The timing half of the stream pipeline: answers NTP requests on the
/// session's timing port while the pipeline runs (TASK-059).
///
/// It opens exactly one UDP socket, and only when ``start()`` is called. The
/// responder factory is injectable so tests exercise the wiring without
/// binding anything.
final class NTPTimingPipeline: RTSPStreamPipeline {
    private let timingPort: Int
    private let responderFactory: NTPResponderFactory
    private var responder: NTPResponding?

    init(timingPort: Int, responderFactory: @escaping NTPResponderFactory = NTPResponderFactoryDefaults.live) {
        self.timingPort = timingPort
        self.responderFactory = responderFactory
    }

    func start() {
        guard responder == nil else { return }
        let responder = responderFactory(timingPort)
        self.responder = responder
        responder.start()
    }

    func stop() {
        responder?.stop()
        responder = nil
    }
}

/// Default factories. The no-op factory is the production placeholder until
/// TASK-060 replaces it; it must never open a socket or create an audio engine.
enum RTSPStreamPipelineFactoryDefaults {
    static let noOp: RTSPStreamPipelineFactory = { _, _, _, _ in
        NoOpRTSPStreamPipeline()
    }
}
