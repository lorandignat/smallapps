import Foundation
import Network

/// Publishes this receiver as `_airplay._tcp`, with `_hap._tcp` beside it on
/// the same listener port (TASK-048).
///
/// The registration does not own a socket of its own: it rides on the same
/// ``ReceiverListener`` and `NWListener` that answers the AirPlay port, so the
/// port a browser resolves is the port that answers (TASK-004, FEAT-001
/// S1a/S1d, `DEC-012`). The `_hap._tcp` registration (``hapPublisher``) is a
/// DNS-SD advertisement only; no second listener is opened. The advertiser owns
/// that listener and translates its states; it wires the listener's
/// ``ReceiverListener/connectionHandler`` to ``RTSPRouter/handle(_:)`` so RTSP
/// requests are detected by request-line protocol token and HTTP/1.1 requests
/// still reach ``HAPServer/handle(_:)`` semantics unchanged.
final class ServiceAdvertiser {

    /// The service type an AirPlay 2 receiver publishes.
    ///
    /// `_raop._tcp` is AirPlay 1 and is not published: increment 1 is AP2 only
    /// (FEAT-001 "In scope").
    static let serviceType = "_airplay._tcp"

    /// The HAP service type published alongside `_airplay._tcp`.
    static let hapServiceType = "_hap._tcp"

    /// Bonjour's limit for a service instance name, in UTF-8 bytes.
    ///
    /// A longer name is refused instead of being truncated: a shortened name is
    /// a different receiver to the Apple TV, and a silent one hides the bug
    /// (TASK-004 criterion 3).
    static let maximumNameBytes = 63

    /// What the advertiser is doing, for the state screen (TASK-005).
    ///
    /// `failed` carries a message, not an `NWError`, because the failures that
    /// are not the system's own — a name too long, a device id that cannot make
    /// a TXT record — have no `NWError`, and the screen shows one kind of
    /// string.
    enum State: Equatable {
        case idle
        case advertising
        case failed(String)
        case stopped
    }

    /// The instance name the Apple TV shows. `PlayTwo` for the app.
    let name: String

    /// The TCP port the service points at: 7000 unless the caller passed
    /// another (`DEC-011`).
    let port: NWEndpoint.Port

    /// The device id carried in the TXT record.
    let deviceID: String

    /// The listener that carries both the registration and the port.
    ///
    /// `nil` until ``start()``, and `nil` after a start that was refused before
    /// a listener was made. So "no listener" is what "published nothing" looks
    /// like, which is what criterion 3 asserts.
    private(set) var listener: ReceiverListener?

    /// The HAP server that answers pairing and arms `controlKeys` (TASK-060).
    ///
    /// One instance per advertisement, shared with ``router``: the router
    /// consults the very server that the pairing exchange updates. `nil` before
    /// ``start()`` and after ``stop()``.
    private(set) var pairingServer: HAPServer?

    /// The router that answers the AirPlay port (TASK-060).
    ///
    /// Built in ``start()`` with ``pairingServer`` and dropped in ``stop()``,
    /// so it never outlives the listener it serves.
    private(set) var router: RTSPRouter?

    /// Called on every state change: on the listener's private queue once the
    /// listener exists, on the caller's thread when a start is refused before
    /// one is made. Set it before ``start()``.
    var onStateChange: ((State) -> Void)?

    /// Publishes the `_hap._tcp` advertisement; injected for tests.
    private let hapPublisher: HAPServicePublisher

    /// Builds the stream pipeline the router creates on `SETUP`; injected for
    /// tests. Defaults to the production chain (TASK-060).
    private let streamPipelineFactory: RTSPStreamPipelineFactory

    private let lock = NSLock()
    private var storedState: State = .idle

    /// The last state reported. Safe to read from any thread.
    var state: State {
        lock.lock()
        defer { lock.unlock() }
        return storedState
    }

    /// Creates the advertiser without starting anything.
    ///
    /// - Parameters:
    ///   - name: the Bonjour instance name; defaults to ``AppInfo/displayName``.
    ///   - port: the port to advertise and answer on; defaults to 7000, which
    ///     is the AirPlay 2 port. The parameter exists so the unit tests can use
    ///     an ephemeral port, because macOS ControlCenter owns 7000 on the test
    ///     host (`DEC-011`, `DEC-012`).
    ///   - deviceID: the TXT record's device id; defaults to this install's
    ///     identity (`DeviceIdentity`).
    ///   - hapPublisher: registers `_hap._tcp`; defaults to Foundation
    ///     `NetService`. Tests inject a spy.
    ///   - streamPipelineFactory: builds the pipeline on `SETUP`; defaults to
    ///     the production chain. Tests inject a spy.
    init(
        name: String = AppInfo.displayName,
        port: NWEndpoint.Port = .init(rawValue: 7000)!,
        deviceID: String = DeviceIdentity.current,
        hapPublisher: HAPServicePublisher = FoundationHAPServicePublisher(),
        streamPipelineFactory: @escaping RTSPStreamPipelineFactory = RTSPStreamPipelineFactoryDefaults.live
    ) {
        self.name = name
        self.port = port
        self.deviceID = deviceID
        self.hapPublisher = hapPublisher
        self.streamPipelineFactory = streamPipelineFactory
    }

    /// Validates the inputs and starts the listener with the service attached.
    ///
    /// A name longer than 63 UTF-8 bytes or a device id that cannot make a TXT
    /// record reports `.failed` and creates no listener: nothing is published,
    /// truncated or otherwise (`AirPlayTXTRecord.init?` requires its caller to
    /// refuse rather than publish a malformed record). Calling `start()` on a
    /// running advertiser does nothing.
    func start() {
        guard listener == nil else { return }

        let byteCount = name.utf8.count
        guard byteCount <= Self.maximumNameBytes else {
            report(.failed(
                "the service name is \(byteCount) UTF-8 bytes; "
                    + "Bonjour allows at most \(Self.maximumNameBytes)"
            ))
            return
        }
        let paired = HAPPairingStore.shared.paired
        guard let record = AirPlayTXTRecord(
            deviceID: deviceID,
            paired: paired
        ) else {
            report(.failed("the device id \(deviceID) cannot make a TXT record"))
            return
        }
        guard let hapRecord = HAPTXTRecord(
            deviceID: deviceID,
            paired: paired
        ) else {
            report(.failed("the device id \(deviceID) cannot make a TXT record"))
            return
        }

        let service = NWListener.Service(
            name: name,
            type: Self.serviceType,
            txtRecord: record.txtRecord
        )
        let listener = ReceiverListener(port: port, service: service)
        // TASK-016/TASK-024: the HAP server answers HTTP; the router detects
        // RTSP/1.0 on the request line and routes it before HTTP handling,
        // while HTTP/1.1 still reaches the HAP server unchanged.
        // TASK-060: exactly one server instance serves pairing and RTSP, so
        // the `controlKeys` it arms are the ones the router checks.
        let server = HAPServer()
        let router = RTSPRouter(
            server: server,
            streamPipelineFactory: streamPipelineFactory
        )
        pairingServer = server
        self.router = router
        listener.connectionHandler = router.handle
        listener.onStateChange = { [weak self] state in
            self?.listenerChanged(state)
        }
        self.listener = listener
        listener.start()

        // TASK-048: `_hap._tcp` beside `_airplay._tcp`, same port, same name;
        // one listener, two advertisements.
        hapPublisher.publish(
            type: Self.hapServiceType,
            name: name,
            port: port.rawValue,
            txtRecord: hapRecord.dictionary
        )
    }

    /// Closes the port and withdraws both registrations; `.stopped` follows.
    ///
    /// The app does not call this yet: TASK-006 owns withdrawing the
    /// advertisement when the app leaves the foreground. The tests call it to
    /// release the port, as `ReceiverListenerTests` does.
    func stop() {
        hapPublisher.withdraw()
        listener?.stop()
        router = nil
        pairingServer = nil
    }

    /// `kDNSServiceErr_PolicyDenied` from `<dns_sd.h>`: the local network
    /// permission was refused, so Bonjour registration is blocked. Spelled out
    /// as a number because the `Network` module does not re-export the
    /// header's constants.
    static let policyDeniedDNSError: Int32 = -72008

    /// Maps the listener's view onto the advertiser's, so the screen has one
    /// state to render.
    ///
    /// Internal rather than private so the tests can drive the policy-denial
    /// branch: no simulator produces it, because the simulator does not
    /// enforce the local network permission, and a device only produces it
    /// once per install.
    ///
    /// A denied registration arrives as the listener's `.waiting`
    /// (`ReceiverListener` reports that as `.failed`), and it must replace
    /// `.advertising` with a `.failed` that says why. Sitting in `.advertising`
    /// while nothing is registered is the failure this task exists to make
    /// visible.
    func listenerChanged(_ state: ReceiverListener.State) {
        switch state {
        case .idle:
            report(.idle)
        case .listening:
            report(.advertising)
        case .failed(let error):
            report(Self.failure(for: error))
        case .cancelled:
            self.listener = nil
            report(.stopped)
        }
    }

    /// The advertiser's `.failed` state for one listener error.
    static func failure(for error: NWError) -> State {
        if case .dns(let code) = error, code == policyDeniedDNSError {
            return .failed(
                "the local network permission was denied, so iOS blocked the "
                    + "_airplay._tcp registration (DNS-SD \(code)); allow "
                    + "PlayTwo in Settings > Privacy & Security > Local Network"
            )
        }
        return .failed("the listener failed: \(error)")
    }

    private func report(_ state: State) {
        lock.lock()
        storedState = state
        lock.unlock()
        onStateChange?(state)
    }
}
