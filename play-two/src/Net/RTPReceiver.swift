import Foundation
import Network

/// Small UDP receiver that emits parsed ``RTPPacket``s (RFC 3550).
///
/// TASK-031: `RTPReceiver` mirrors ``ReceiverListener`` — it owns the socket,
/// binds a UDP port with `Network.framework`, calls ``onPacket`` with
/// `(RTPPacket) -> Void` for every datagram that parses, and exposes state
/// changes through ``onStateChange`` (and ``state``). Unlike
/// `ReceiverListener` it speaks UDP (`NWParameters.udp`, datagram preserving
/// `receiveMessage`) instead of TCP, and it filters: datagrams that fail
/// `RTPPacket.parse` are dropped, only well-formed RTP reaches ``onPacket``.
///
/// Nothing about RTP is invented here; payload decryption (FEAT-005/006
/// callers) and retransmission are out of scope.
final class RTPReceiver {

    /// What the receiver is doing. `failed` carries the `NWError` the system
    /// reported, so a caller can show it instead of guessing.
    enum State: Equatable {
        case idle
        case listening
        case failed(NWError)
        case cancelled
    }

    /// The port this receiver binds.
    ///
    /// `NWEndpoint.Port.any` (port 0) asks the kernel for an ephemeral port,
    /// which is what tests use; the default binds nothing fixed. The number
    /// actually bound is available on the underlying listener only once
    /// `.listening` is reported; it is not surfaced here.
    let port: NWEndpoint.Port

    /// Called on the receiver's private queue for every datagram that parses
    /// as an ``RTPPacket``. Malformed datagrams are dropped silently.
    var onPacket: ((RTPPacket) -> Void)?

    /// Called on the receiver's private queue on every state change. Set it
    /// before ``start()``; the receiver holds the only reference to the queue.
    var onStateChange: ((State) -> Void)?

    /// Current state; updated just before ``onStateChange`` fires.
    private(set) var state: State = .idle

    private let queue = DispatchQueue(label: "com.lorand.playtwo.rtp-receiver")
    private var listener: NWListener?
    /// UDP "connections" — one per remote sender — confined to `queue`.
    private var connections: [NWConnection] = []

    /// Creates a receiver on `port`, defaulting to `NWEndpoint.Port.any`
    /// (ephemeral).
    init(port: NWEndpoint.Port = .any) {
        self.port = port
    }

    /// Binds ``port`` and starts receiving datagrams.
    ///
    /// The outcome arrives through ``onStateChange``: `.listening` once the
    /// port is bound, `.failed` when it is not. Calling `start()` on a running
    /// receiver does nothing.
    func start() {
        guard listener == nil else { return }

        let parameters = NWParameters.udp
        // Lets a restart after `stop()` rebind while the previous socket is
        // still releasing; it does not let a second receiver share a port.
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
    /// `stop()` on a stopped receiver does nothing.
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
    /// `queue`. Unparseable datagrams are dropped; `onPacket` gets only
    /// well-formed RTP.
    private func receive(on connection: NWConnection) {
        // `receiveMessage` delivers one complete UDP datagram per call;
        // re-armed below. (iOS 15/16 Network.framework API.)
        connection.receiveMessage { [weak self] data, _, _, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty, let packet = RTPPacket.parse(data) {
                self.onPacket?(packet)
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
            // failure, mirroring `ReceiverListener`.
            transition(to: .failed(error))
        case .ready:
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
