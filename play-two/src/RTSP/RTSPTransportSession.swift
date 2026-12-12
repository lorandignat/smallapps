import Foundation

/// Pure transport `SETUP` handler for a binary-plist type-96 audio stream.
///
/// Given a `SETUP` whose body is a plist dictionary with exactly one `streams`
/// dictionary carrying `type == 96`, answers status 200 with a `Session`
/// header, a `Transport` header built from the injected server ports, and a
/// binary-plist body echoing the stream with the server's data + control ports
/// replacing any client ports. The stream `SETUP` must carry a 32-byte `shk`
/// payload key at top level or in the type-96 stream. Anything else is invalid
/// (status 400, no `Session`, no key). No socket, no I/O, no router.
final class RTSPTransportSession {

    /// Server transport ports supplied per `SETUP`:
    /// `(server data port, server control port, timing port)`.
    typealias ServerPorts = (Int, Int, Int)

    /// Injected source of server transport ports.
    typealias ServerPortProvider = () -> ServerPorts

    /// Result of handling `SETUP`, rendered by `RTSPResponse.response`.
    struct Result: Equatable {
        let status: Int
        let headers: [String: String]
        let body: Data

        /// Rejected `SETUP`: status 400, no `Session`, no body.
        static let invalid = Result(status: 400, headers: [:], body: Data())

        /// No active session (before `SETUP` or after `TEARDOWN`): status 454,
        /// no `Session` header, no body.
        static let sessionNotFound = Result(status: 454, headers: [:], body: Data())
    }

    /// `Session` header value for the first (only) stream.
    static let sessionID = 1

    /// Type-96 (ALAC) audio stream.
    static let audioStreamType = 96

    /// `Session` header name.
    static let sessionHeader = "Session"

    /// `Transport` header name.
    static let transportHeader = "Transport"

    let serverPortProvider: ServerPortProvider

    init(serverPortProvider: @escaping ServerPortProvider) {
        self.serverPortProvider = serverPortProvider
    }

    /// Validated payload key from the current `SETUP`; cleared on every invalid
    /// or replacement `SETUP` and when `TEARDOWN` ends the session. Read-only to
    /// callers. Never logged.
    private(set) var payloadKey: PayloadKey?

    /// Server transport ports selected for the current `SETUP`; nil before a
    /// successful `SETUP`, after an invalid `SETUP` and after `TEARDOWN`.
    private(set) var serverPorts: ServerPorts?

    /// Current session state; starts as `idle`, transitions on SETUP/RECORD/PAUSE/FLUSH/TEARDOWN.
    private(set) var sessionState: SessionState = .idle

    /// Session state machine.
    enum SessionState: Equatable {
        case idle          // no SETUP yet
        case ready         // SETUP completed, ready for RECORD
        case recording     // RECORD in progress
        case paused        // PAUSE in progress
        case ended         // TEARDOWN completed
    }

    /// Current session volume, 0.0...1.0, default 0.5.
    private var volume: Float = 0.5

    /// Handles one binary-plist `SETUP` request.
    func handleSetup(_ request: RTSPRequest) -> Result {
        payloadKey = nil
        serverPorts = nil
        sessionState = .idle

        guard let parsed = Self.parseSingleType96Stream(from: request.body) else {
            return .invalid
        }
        guard let streamPayloadKey = Self.payloadKey(root: parsed.root, stream: parsed.stream) else {
            return .invalid
        }

        let (serverDataPort, serverControlPort, timingPort) = serverPortProvider()

        let transport = "RTP/AVP/UDP;unicast"
            + ";server_port=\(serverDataPort)"
            + ";control_port=\(serverControlPort)"
            + ";timing_port=\(timingPort)"

        var replyStream = parsed.stream
        replyStream["dataPort"] = serverDataPort
        replyStream["controlPort"] = serverControlPort

        var replyRoot = parsed.root
        replyRoot["streams"] = [replyStream]

        guard let body = try? PropertyListSerialization.data(
            fromPropertyList: replyRoot,
            format: .binary,
            options: 0
        ) else {
            return .invalid
        }

        payloadKey = streamPayloadKey
        serverPorts = (serverDataPort, serverControlPort, timingPort)
        sessionState = .ready
        return Result(
            status: 200,
            headers: [
                Self.sessionHeader: String(Self.sessionID),
                Self.transportHeader: transport,
            ],
            body: body
        )
    }

    /// Handles a `RECORD` request.
    func handleRecord() -> Result {
        guard hasActiveSession else { return .sessionNotFound }
        sessionState = .recording
        return resultWithStatus(200)
    }

    /// Handles a `PAUSE` request.
    func handlePause() -> Result {
        guard hasActiveSession else { return .sessionNotFound }
        sessionState = .paused
        return resultWithStatus(200)
    }

    /// Handles a `FLUSH` request.
    func handleFlush() -> Result {
        guard hasActiveSession else { return .sessionNotFound }
        sessionState = .recording
        return resultWithStatus(200)
    }

    /// Handles a `TEARDOWN` request.
    func handleTeardown() -> Result {
        guard hasActiveSession else { return .sessionNotFound }
        sessionState = .ended
        payloadKey = nil
        serverPorts = nil
        return resultWithStatus(200)
    }

    /// A `SETUP` completed and no `TEARDOWN` has ended the session yet.
    private var hasActiveSession: Bool {
        switch sessionState {
        case .ready, .recording, .paused:
            return true
        case .idle, .ended:
            return false
        }
    }

    // MARK: - Parameter methods

    /// Handles a `GET_PARAMETER` request.
    ///
    /// The body is optional: a real Apple TV sends an empty-body keepalive, and
    /// the current volume is answered either way as a binary plist.
    func handleGetParameter(_ body: Data = Data()) -> RTSPTransportSession.Result {
        let replyBody = try? PropertyListSerialization.data(
            fromPropertyList: ["volume": volume],
            format: .binary,
            options: 0
        )
        return RTSPTransportSession.Result(
            status: 200,
            headers: [
                RTSPTransportSession.sessionHeader: String(RTSPTransportSession.sessionID),
            ],
            body: replyBody ?? Data()
        )
    }

    /// Handles a `SET_PARAMETER` request.
    ///
    /// Requires a plist dictionary with a numeric `volume` (Int, Double or
    /// Float); the value is clamped into `0.0...1.0`. Anything else is 400 and
    /// leaves the stored volume unchanged.
    func handleSetParameter(_ body: Data) -> RTSPTransportSession.Result {
        guard let plist = try? PropertyListSerialization.propertyList(
            from: body,
            format: nil
        ) as? [String: Any],
              let volumeValue = Self.numericVolume(plist["volume"]) else {
            return RTSPTransportSession.Result(
                status: 400,
                headers: [:],
                body: Data()
            )
        }
        volume = min(max(volumeValue, 0.0), 1.0)
        return RTSPTransportSession.Result(
            status: 200,
            headers: [
                RTSPTransportSession.sessionHeader: String(RTSPTransportSession.sessionID),
            ],
            body: Data()
        )
    }

    /// Handles an `ANNOUNCE` request.
    ///
    /// A real AirPlay `ANNOUNCE` body is raw SDP text (`application/sdp`); a
    /// plist dictionary carrying an `sdp` string is also accepted. It must
    /// describe a type-96 audio stream (`m=audio ... RTP/AVP 96`); anything
    /// else is 400.
    func handleAnnounce(_ body: Data) -> RTSPTransportSession.Result {
        guard let sdp = Self.sdpText(from: body),
              Self.describesType96Audio(sdp) else {
            return RTSPTransportSession.Result(
                status: 400,
                headers: [:],
                body: Data()
            )
        }
        return RTSPTransportSession.Result(
            status: 200,
            headers: [
                RTSPTransportSession.sessionHeader: String(RTSPTransportSession.sessionID),
            ],
            body: Data()
        )
    }

    // MARK: - Method dispatch helpers

    /// Dispatch an RTSP method to the appropriate handler.
    func dispatch(method: String, request: RTSPRequest) -> RTSPTransportSession.Result {
        _ = request.header("CSeq") ?? "0"
        let body = request.body

        switch method {
        case "RECORD":
            return handleRecord()
        case "PAUSE":
            return handlePause()
        case "FLUSH":
            return handleFlush()
        case "TEARDOWN":
            return handleTeardown()
        case "GET_PARAMETER":
            return handleGetParameter(body)
        case "SET_PARAMETER":
            return handleSetParameter(body)
        case "ANNOUNCE":
            return handleAnnounce(body)
        default:
            return RTSPTransportSession.Result(
                status: 400,
                headers: [:],
                body: Data()
            )
        }
    }

    // MARK: - Result helpers

    private func resultWithStatus(_ status: Int) -> RTSPTransportSession.Result {
        RTSPTransportSession.Result(
            status: status,
            headers: [
                RTSPTransportSession.sessionHeader: String(RTSPTransportSession.sessionID),
            ],
            body: Data()
        )
    }

    // MARK: - Parsing

    private struct ParsedStreams {
        let root: [String: Any]
        let stream: [String: Any]
    }

    /// Requires a readable plist dictionary whose `streams` array holds exactly
    /// one dictionary with `type == 96`. `dataPort`/`controlPort`, when present,
    /// must be integers. Returns `nil` for empty, non-plist, ambiguous or
    /// non-type-96 bodies.
    private static func parseSingleType96Stream(from body: Data) -> ParsedStreams? {
        guard !body.isEmpty else { return nil }
        guard let plist = try? PropertyListSerialization.propertyList(
            from: body,
            format: nil
        ) else { return nil }
        guard let root = plist as? [String: Any] else { return nil }
        guard let streams = root["streams"] as? [[String: Any]] else { return nil }
        guard streams.count == 1, let stream = streams.first else { return nil }
        guard integer(stream["type"]) == audioStreamType else { return nil }

        if let dataPort = stream["dataPort"], integer(dataPort) == nil { return nil }
        if let controlPort = stream["controlPort"], integer(controlPort) == nil { return nil }

        return ParsedStreams(root: root, stream: stream)
    }

    /// Extracts the required 32-byte `shk`, preferring top-level `shk` and
    /// falling back to `shk` in the type-96 stream. Presence in either location
    /// satisfies the requirement; a present value is never replaced with a
    /// second location's value. Only plist `Data` of exactly 32 bytes is
    /// accepted. The key material is neither returned in errors nor logged.
    private static func payloadKey(root: [String: Any], stream: [String: Any]) -> PayloadKey? {
        let shkValue: Any?
        if let topLevelShk = root["shk"] {
            shkValue = topLevelShk
        } else if let streamShk = stream["shk"] {
            shkValue = streamShk
        } else {
            shkValue = nil
        }

        guard let shkValue = shkValue, let shkData = shkValue as? Data else { return nil }
        return try? PayloadKey(bytes: shkData)
    }

    /// Strict integer check: only actual integer plist values are accepted;
    /// booleans, floating point, strings and anything else are rejected.
    private static func integer(_ value: Any?) -> Int? {
        guard let value = value else { return nil }

        guard let number = value as? NSNumber else { return nil }

        let typeRef = number as CFTypeRef
        guard CFGetTypeID(typeRef) == CFNumberGetTypeID() else { return nil }

        let numberRef = number as CFNumber
        guard !CFNumberIsFloatType(numberRef) else { return nil }

        return value as? Int
    }

    /// Numeric `volume` from a plist value: Int, Double and Float are accepted;
    /// booleans, strings and everything else are rejected.
    private static func numericVolume(_ value: Any?) -> Float? {
        guard let value = value, let number = value as? NSNumber else { return nil }
        guard CFGetTypeID(number as CFTypeRef) == CFNumberGetTypeID() else { return nil }
        return number.floatValue
    }

    /// The SDP text of an `ANNOUNCE` body: raw UTF-8 SDP, or an `sdp` string
    /// inside a plist dictionary.
    private static func sdpText(from body: Data) -> String? {
        guard !body.isEmpty else { return nil }
        if let plist = try? PropertyListSerialization.propertyList(
            from: body,
            format: nil
        ) as? [String: Any], let sdp = plist["sdp"] as? String {
            return sdp
        }
        return String(data: body, encoding: .utf8)
    }

    /// Whether the SDP carries a type-96 audio media line
    /// (`m=audio ... RTP/AVP 96`).
    private static func describesType96Audio(_ sdp: String) -> Bool {
        sdp.components(separatedBy: .newlines).contains { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces).lowercased()
            guard trimmed.hasPrefix("m=audio ") else { return false }
            return trimmed.contains("rtp/avp 96")
        }
    }
}
