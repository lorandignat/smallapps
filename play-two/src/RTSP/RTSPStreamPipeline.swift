import Foundation
import Network

/// The receive and playback chain for one AirPlay stream (FEAT-012).
///
/// A pipeline owns the production `RTPReceiver`, `AudioBuffer`, `AudioOutput`,
/// `PlaybackCoordinator` and the NTP timing responder. Only its lifecycle is
/// exposed: the router creates it after a successful `SETUP`, starts it on
/// `RECORD` and stops it on `TEARDOWN`.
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

/// Lifecycle-only pipeline for tests and inert defaults.
///
/// It deliberately owns nothing and opens no socket, so the router can be
/// exercised end to end without binding RTP ports, a timing socket or
/// constructing an `AVAudioEngine`.
final class NoOpRTSPStreamPipeline: RTSPStreamPipeline {
    func start() {}
    func stop() {}
}

/// The production receive → decrypt → decode → play chain (TASK-060).
///
/// Creating a pipeline is free of sockets, audio hardware and crypto state:
/// the initializer only stores the session's payload key and ports. That
/// matters because the router builds one on every successful `SETUP`.
/// ``start()`` (on `RECORD`) constructs the `RTPReceiver` on the data port, the
/// jitter buffer, the audio output, the coordinator and the NTP timing
/// responder; ``stop()`` tears them down in reverse.
final class ProductionRTSPStreamPipeline: RTSPStreamPipeline {

    /// The 32-byte stream key handed to the payload decryptor.
    let payloadKey: PayloadKey

    /// The UDP port the RTP receiver binds.
    let dataPort: Int

    /// The session's control port.
    ///
    /// Reserved for the retransmit path: no sender address reaches the
    /// pipeline yet, so nothing sends on it in this task.
    let controlPort: Int

    /// The UDP port the NTP timing responder binds.
    let timingPort: Int

    private let lock = NSLock()
    private var coordinator: PlaybackCoordinator?
    private var timing: NTPTimingPipeline?

    init(payloadKey: PayloadKey,
         dataPort: Int,
         controlPort: Int,
         timingPort: Int) {
        self.payloadKey = payloadKey
        self.dataPort = dataPort
        self.controlPort = controlPort
        self.timingPort = timingPort
    }

    func start() {
        lock.lock()
        guard coordinator == nil else {
            lock.unlock()
            return
        }
        // Constructing these opens no socket and starts no audio engine; the
        // sockets and the engine come up in `coordinator.start()` below.
        let receiver = RTPReceiver(port: Self.port(for: dataPort))
        let coordinator = PlaybackCoordinator(
            receiver: receiver,
            buffer: AudioBuffer(),
            output: AudioOutput(),
            payloadKey: payloadKey,
            decryptPayload: Self.decrypt
        )
        let timing = NTPTimingPipeline(timingPort: timingPort)
        self.coordinator = coordinator
        self.timing = timing
        lock.unlock()

        do {
            // Starts the audio output, then the RTP receiver on the data port.
            try coordinator.start()
        } catch {
            // No audio path means nothing to play: release whatever was made
            // rather than leaving a half-started pipeline behind.
            stop()
            return
        }
        timing.start()
    }

    func stop() {
        lock.lock()
        let timing = self.timing
        let coordinator = self.coordinator
        self.timing = nil
        self.coordinator = nil
        lock.unlock()

        // Reverse of start: the timing responder, then the receive/playback
        // chain (which stops the receiver and the output). Both are no-ops when
        // never started.
        timing?.stop()
        coordinator?.stop()
    }

    // MARK: - Payload decryption bridge

    /// `PlaybackCoordinator`'s seam is packet-shaped, while
    /// `RTPPayloadDecryptor` takes a serialized datagram. Rebuild the datagram
    /// from the parsed packet and decrypt it.
    static func decrypt(_ packet: RTPPacket, payloadKey: PayloadKey) throws -> Data {
        try RTPPayloadDecryptor(payloadKey: payloadKey).decrypt(datagram(for: packet))
    }

    /// The UDP datagram `packet` was parsed from: the 12-byte RTP fixed header
    /// rebuilt big-endian from the packet's fields, then its payload.
    ///
    /// `RTPPacket.parse` rejects CSRC lists, header extensions and padding, so
    /// for every packet the receiver delivers this is byte-identical to the
    /// received datagram.
    static func datagram(for packet: RTPPacket) -> Data {
        var bytes: [UInt8] = [
            0x80, // V=2, P=0, X=0, CC=0
            (packet.marker ? 0x80 : 0) | (packet.payloadType & 0x7F),
        ]
        append(packet.sequenceNumber, to: &bytes)
        append(packet.timestamp, to: &bytes)
        append(packet.ssrc, to: &bytes)

        var datagram = Data(bytes)
        datagram.append(packet.payload)
        return datagram
    }

    private static func append(_ value: UInt16, to bytes: inout [UInt8]) {
        bytes.append(UInt8((value >> 8) & 0xFF))
        bytes.append(UInt8(value & 0xFF))
    }

    private static func append(_ value: UInt32, to bytes: inout [UInt8]) {
        bytes.append(UInt8((value >> 24) & 0xFF))
        bytes.append(UInt8((value >> 16) & 0xFF))
        bytes.append(UInt8((value >> 8) & 0xFF))
        bytes.append(UInt8(value & 0xFF))
    }

    /// The server port as a `NWEndpoint.Port`; an impossible number asks the
    /// kernel for an ephemeral port rather than trapping.
    private static func port(for value: Int) -> NWEndpoint.Port {
        UInt16(exactly: value).flatMap { NWEndpoint.Port(rawValue: $0) } ?? .any
    }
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

/// Default factories.
enum RTSPStreamPipelineFactoryDefaults {
    /// Inert factory: no socket, no audio engine. Used by tests and by any
    /// caller that only wants the router's lifecycle.
    static let noOp: RTSPStreamPipelineFactory = { _, _, _, _ in
        NoOpRTSPStreamPipeline()
    }

    /// The production factory (TASK-060): the real receive/playback chain.
    /// It opens no socket; the pipeline does that in `start()`, on `RECORD`.
    static let live: RTSPStreamPipelineFactory = { payloadKey, dataPort, controlPort, timingPort in
        ProductionRTSPStreamPipeline(
            payloadKey: payloadKey,
            dataPort: dataPort,
            controlPort: controlPort,
            timingPort: timingPort
        )
    }
}
