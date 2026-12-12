import Foundation
import Network

/// Small UDP server that answers NTP timing requests (RFC 5905 subset).
///
/// TASK-059: the AirPlay sender uses the session's timing port to estimate the
/// offset between its clock and ours. It sends a 48-byte NTP request and
/// expects a 48-byte server reply. `NTPResponder` mirrors ``RTPReceiver``: it
/// owns the socket, binds a UDP port with `Network.framework`, and keeps
/// serving until ``stop()``.
///
/// Only what the sender needs is implemented: mode 4 (server), the origin
/// timestamp echoed from the request, and receive/transmit timestamps from an
/// injected clock. The leap indicator, version and the remaining header fields
/// stay at zero; leap seconds, authentication and PTP are out of scope.
final class NTPResponder {

    /// Where the responder gets the time it stamps into replies. Injected so
    /// tests get exact timestamps; production passes `Date`.
    typealias Clock = () -> Date

    /// What the responder is doing. `failed` carries the `NWError` the system
    /// reported, so a caller can show it instead of guessing.
    enum State: Equatable {
        case idle
        case listening
        case failed(NWError)
        case cancelled
    }

    /// Seconds from the NTP epoch (1900-01-01) to the Unix epoch.
    static let epochOffset: TimeInterval = 2_208_988_800

    /// The size of an NTP request and of its reply.
    static let packetLength = 48

    /// The port this responder binds.
    ///
    /// `NWEndpoint.Port.any` (port 0) asks the kernel for an ephemeral port,
    /// which is what tests use; nothing fixed is bound by default. The number
    /// actually bound appears in ``boundPort`` once `.listening` is reported.
    let port: NWEndpoint.Port

    /// The port the listener was assigned, available after `.listening`.
    private(set) var boundPort: NWEndpoint.Port?

    /// Called on the responder's private queue on every state change. Set it
    /// before ``start()``; the responder holds the only reference to the queue.
    var onStateChange: ((State) -> Void)?

    /// Current state; updated just before ``onStateChange`` fires.
    private(set) var state: State = .idle

    private let clock: Clock
    private let queue = DispatchQueue(label: "com.lorand.playtwo.ntp-responder")
    private var listener: NWListener?
    /// UDP "connections" — one per remote sender — confined to `queue`.
    private var connections: [NWConnection] = []

    /// Creates a responder on `port` (default ephemeral), reading the time from
    /// `clock` (default `Date`).
    init(port: NWEndpoint.Port = .any, clock: @escaping Clock = { Date() }) {
        self.port = port
        self.clock = clock
    }

    /// Binds ``port`` and starts answering datagrams.
    ///
    /// The outcome arrives through ``onStateChange``: `.listening` once the
    /// port is bound, `.failed` when it is not. Calling `start()` on a running
    /// responder does nothing.
    func start() {
        guard listener == nil else { return }

        let parameters = NWParameters.udp
        // Lets a restart after `stop()` rebind while the previous socket is
        // still releasing; it does not let a second responder share a port.
        parameters.allowLocalEndpointReuse = true

        do {
            let listener = try NWListener(using: parameters, on: port)
            listener.stateUpdateHandler = { [weak self] state in
                self?.report(state)
            }
            listener.newConnectionHandler = { [weak self] connection in
                self?.answer(connection)
            }
            self.listener = listener
            listener.start(queue: queue)
        } catch let error as NWError {
            transition(to: .failed(error))
        } catch {
            // `NWListener` only throws `NWError`; keep the switch exhaustive
            // without crashing should that change.
            transition(to: .failed(.posix(.EINVAL)))
        }
    }

    /// Closes the socket; `.cancelled` follows once it is closed. Calling
    /// `stop()` on a stopped responder does nothing.
    func stop() {
        if let listener = listener {
            self.listener = nil
            listener.cancel()
        }
        queue.async { [weak self] in
            guard let self = self else { return }
            let open = self.connections
            self.connections.removeAll()
            for connection in open {
                connection.cancel()
            }
        }
    }

    // MARK: - Reply

    /// The 48-byte server reply for one datagram, or `nil` when the datagram is
    /// not a complete NTP request.
    ///
    /// Byte 0 is `0x24` (LI 0, VN 4, mode 4 = server); the origin timestamp
    /// (bytes 24..31) echoes the request's transmit timestamp (bytes 40..47);
    /// the receive (32..39) and transmit (40..47) timestamps come from
    /// `clock`. The responder answers synchronously, so arrival and departure
    /// share one clock reading.
    static func response(for request: Data, clock: Clock) -> Data? {
        let requestBytes = [UInt8](request)
        guard requestBytes.count >= packetLength else { return nil }

        let now = clock()
        let (seconds, fraction) = timestamp(for: now)

        var reply = [UInt8](repeating: 0, count: packetLength)
        reply[0] = 0x24
        reply.replaceSubrange(24..<32, with: requestBytes[40..<48])
        write(seconds, into: &reply, at: 32)
        write(fraction, into: &reply, at: 36)
        write(seconds, into: &reply, at: 40)
        write(fraction, into: &reply, at: 44)
        return Data(reply)
    }

    /// NTP 64-bit fixed point: seconds since 1900-01-01 in the high word,
    /// binary fraction of a second in the low word.
    static func timestamp(for date: Date) -> (seconds: UInt32, fraction: UInt32) {
        // Dates before the NTP epoch cannot be represented; clamp to it.
        let ntp = max(0, date.timeIntervalSince1970 + epochOffset)
        let whole = ntp.rounded(.down)
        // Era 1 (after 2036) wraps in the 32-bit seconds field, as NTP does.
        let seconds = UInt32(truncatingIfNeeded: UInt64(whole))
        let fractionValue = (ntp - whole) * 4_294_967_296
        let fraction = UInt32(min(fractionValue, 4_294_967_295))
        return (seconds, fraction)
    }

    private static func write(_ value: UInt32, into bytes: inout [UInt8], at offset: Int) {
        bytes[offset] = UInt8(truncatingIfNeeded: value >> 24)
        bytes[offset + 1] = UInt8(truncatingIfNeeded: value >> 16)
        bytes[offset + 2] = UInt8(truncatingIfNeeded: value >> 8)
        bytes[offset + 3] = UInt8(truncatingIfNeeded: value)
    }

    // MARK: - UDP

    /// Starts reading datagrams on a sender connection. Runs on `queue`.
    private func answer(_ connection: NWConnection) {
        connections.append(connection)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self = self else { return }
            switch state {
            case .failed, .cancelled:
                self.forget(connection)
            default:
                break
            }
        }
        connection.start(queue: queue)
        receive(on: connection)
    }

    /// One `receiveMessage` per datagram, re-armed while no error. Runs on
    /// `queue`. Datagrams shorter than an NTP request are dropped silently and
    /// the connection keeps reading.
    private func receive(on connection: NWConnection) {
        // `receiveMessage` delivers one complete UDP datagram per call;
        // re-armed below. (iOS 15/16 Network.framework API.)
        connection.receiveMessage { [weak self] data, _, _, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty,
               let reply = NTPResponder.response(for: data, clock: self.clock) {
                connection.send(
                    content: reply,
                    contentContext: .defaultMessage,
                    isComplete: true,
                    completion: .contentProcessed { _ in }
                )
            }
            if error == nil {
                self.receive(on: connection)
            } else {
                self.forget(connection)
            }
        }
    }

    /// Removes `connection` from `connections`. Runs on `queue`.
    private func forget(_ connection: NWConnection) {
        if let index = connections.firstIndex(where: { $0 === connection }) {
            connections.remove(at: index)
        }
    }

    // MARK: - State

    private func report(_ listenerState: NWListener.State) {
        switch listenerState {
        case .setup:
            transition(to: .idle)
        case .waiting(let error):
            // A waiting listener is not serving its port; report it as a
            // failure, mirroring `RTPReceiver`.
            transition(to: .failed(error))
        case .ready:
            boundPort = listener?.port
            transition(to: .listening)
        case .failed(let error):
            transition(to: .failed(error))
        case .cancelled:
            transition(to: .cancelled)
        @unknown default:
            break
        }
    }

    private func transition(to newState: State) {
        state = newState
        onStateChange?(newState)
    }
}

/// The lifecycle surface a stream pipeline needs from a timing responder.
///
/// `NTPResponder` is the production implementation; tests inject a spy so a
/// pipeline test never binds a socket.
protocol NTPResponding: AnyObject {
    func start()
    func stop()
}

extension NTPResponder: NTPResponding {}
