import Foundation

/// The packet-emitting half of `RTPReceiver` the coordinator needs (TASK-037).
///
/// `RTPReceiver` itself owns a UDP socket, so a unit test cannot start it.
/// This narrow protocol lets the production receiver be injected unchanged
/// while tests substitute a fake source; it adds no behaviour.
protocol RTPPacketSource: AnyObject {
    var onPacket: ((RTPPacket) -> Void)? { get set }
    func start()
    func stop()
}

extension RTPReceiver: RTPPacketSource {}

/// Ties reception, buffering, decoding and playback together for one stream
/// (TASK-037).
///
/// Every collaborator is injected: the packet source (normally an
/// `RTPReceiver`), the jitter `AudioBuffer`, the `AudioOutput`, the 32-byte
/// `PayloadKey`, the payload-decryption seam and the retransmit sink. Nothing
/// opens a socket, creates an `AVAudioEngine` or performs crypto in `init`, so
/// the coordinator can be exercised on a simulator.
///
/// **Payload decryption is a seam, not an implementation.** FEAT-006 has no
/// task that decrypts RTP payloads yet, and the algorithm is still an open BA
/// question. The seam is deliberately algorithm-neutral: production must pass
/// a real decryptor; tests pass a fixture seam. No fake crypto lives here.
///
/// Each received packet is sequence-checked, queued in the jitter buffer and
/// then drained in timestamp order. A forward gap within the buffer window
/// emits one `RetransmitRequest` per missing sequence, which is what lets a
/// sender resend the packet that fills the hole. The packet that revealed the
/// gap is still buffered and played.
final class PlaybackCoordinator {

    /// What the coordinator is doing. Independent of the receiver's own
    /// `RTPReceiver.State`: the coordinator is `.running` from `start()` until
    /// `stop()`, and a later socket failure is reported by the receiver.
    enum State: Equatable {
        case idle
        case running
    }

    /// Maps a whole RTP packet plus the 32-byte payload key to a decodable
    /// frame. Receives the full packet so the decryptor can build the nonce and
    /// AAD from its header; may throw to reject a packet that fails
    /// authentication or is malformed.
    typealias PayloadDecryptor = (RTPPacket, PayloadKey) throws -> Data

    /// Decodes one ALAC frame to 16-bit little-endian PCM. Defaults to the
    /// real decoder; injected so a test can observe the input without decoding.
    typealias Decoder = (Data) throws -> Data

    /// Sends one already-built retransmit request. Production would put the
    /// bytes on the UDP control socket; tests record them.
    typealias RetransmitSender = (Data) -> Void

    private let receiver: RTPPacketSource
    private let buffer: AudioBuffer
    private let output: AudioOutput
    private let payloadKey: PayloadKey
    private let decryptPayload: PayloadDecryptor
    private let decode: Decoder
    private let sendRetransmit: RetransmitSender
    private let eventLog: EventLog?

    private let lock = NSLock()
    private var currentState: State = .idle
    private var lastSequenceNumber: UInt16?

    /// The coordinator's lifecycle state. Safe to read from any queue.
    var state: State {
        lock.lock()
        defer { lock.unlock() }
        return currentState
    }

    /// - Parameters:
    ///   - receiver: Packet source; its `onPacket` is replaced with the
    ///     coordinator's handler. Supply an `RTPReceiver` in production.
    ///   - buffer: Jitter buffer the coordinator enqueues into and drains.
    ///   - output: Playback sink; `start()` is called before packets are
    ///     scheduled.
    ///   - payloadKey: The 32-byte payload key handed to ``PayloadDecryptor``.
    ///   - decryptPayload: Real payload decryption. Required: there is no
    ///     default, so no fake crypto can ship accidentally.
    ///   - decode: ALAC frame decoder; defaults to `ALACDecoder.decode`.
    ///   - sendRetransmit: Sink for `RetransmitRequest.make` output.
    ///   - eventLog: Optional diagnostic log for retransmit and decode events.
    init(receiver: RTPPacketSource,
         buffer: AudioBuffer,
         output: AudioOutput,
         payloadKey: PayloadKey,
         decryptPayload: @escaping PayloadDecryptor,
         decode: @escaping Decoder = ALACDecoder.decode,
         sendRetransmit: @escaping RetransmitSender = { _ in },
         eventLog: EventLog? = nil) {
        self.receiver = receiver
        self.buffer = buffer
        self.output = output
        self.payloadKey = payloadKey
        self.decryptPayload = decryptPayload
        self.decode = decode
        self.sendRetransmit = sendRetransmit
        self.eventLog = eventLog

        receiver.onPacket = { [weak self] packet in
            self?.handlePacket(packet)
        }
    }

    /// Starts playback, then the packet source. If the output cannot start,
    /// the source is left stopped and the error is propagated.
    ///
    /// Calling `start()` while already running does nothing.
    func start() throws {
        lock.lock()
        let alreadyRunning = currentState == .running
        lock.unlock()
        guard !alreadyRunning else { return }

        try output.start()
        receiver.start()

        lock.lock()
        currentState = .running
        lock.unlock()
        eventLog?.record("Playback started")
    }

    /// Stops the source and playback and returns to `.idle`. Safe to call when
    /// already idle.
    func stop() {
        lock.lock()
        currentState = .idle
        lastSequenceNumber = nil
        lock.unlock()

        receiver.stop()
        output.stop()
        eventLog?.record("Playback stopped")
    }

    /// Handles one received RTP packet.
    ///
    /// A forward sequence gap within the buffer window emits one retransmit
    /// request per missing sequence. The packet is then enqueued and the
    /// buffer is drained in timestamp order; each drained packet is decrypted
    /// (with the whole packet and the payload key), decoded and scheduled. A
    /// decryption or decode failure is logged and skips that packet only — no
    /// PCM is scheduled for it.
    func handlePacket(_ packet: RTPPacket) {
        for missing in noteSequence(packet) {
            sendRetransmit(RetransmitRequest.make(missingSequence: missing))
            eventLog?.record("retransmit issued: sequence \(missing)")
        }

        buffer.enqueue(packet)
        drainBuffer()
    }

    // MARK: - Sequence tracking

    /// Records `packet`'s sequence number and returns the sequences missing
    /// before it, but only for a forward gap no wider than the buffer window.
    /// Duplicates and late packets return nothing and do not move the marker.
    private func noteSequence(_ packet: RTPPacket) -> [UInt16] {
        lock.lock()
        defer { lock.unlock() }

        guard let previous = lastSequenceNumber else {
            lastSequenceNumber = packet.sequenceNumber
            return []
        }

        let distance = forwardDistance(from: previous, to: packet.sequenceNumber)
        guard distance > 0, distance <= Int(UInt16.max / 2) else {
            return [] // duplicate (0) or a late retransmission (> half space)
        }
        lastSequenceNumber = packet.sequenceNumber

        guard distance > 1, distance <= buffer.depth + 1 else {
            return [] // contiguous, or a jump beyond what the buffer can recover
        }
        return (1..<distance).map { previous &+ UInt16($0) }
    }

    /// Forward distance on the wrapping 16-bit RTP sequence space.
    private func forwardDistance(from: UInt16, to: UInt16) -> Int {
        let delta = Int(to) - Int(from)
        return delta >= 0 ? delta : delta + Int(UInt16.max) + 1
    }

    // MARK: - Decode and schedule

    /// Drains every buffered packet, earliest timestamp first. Stops on an
    /// empty buffer without reading it, so an idle drain is not an underrun.
    private func drainBuffer() {
        while buffer.count > 0, let packet = buffer.dequeue() {
            let frame: Data
            do {
                frame = try decryptPayload(packet, payloadKey)
            } catch {
                eventLog?.record("decrypt failure: sequence \(packet.sequenceNumber): \(error)")
                continue
            }
            let pcm: Data
            do {
                pcm = try decode(frame)
            } catch {
                eventLog?.record("decode failure: sequence \(packet.sequenceNumber): \(error)")
                continue
            }
            do {
                try output.schedule(pcm)
            } catch {
                eventLog?.record("output failure: sequence \(packet.sequenceNumber): \(error)")
            }
        }
    }
}
