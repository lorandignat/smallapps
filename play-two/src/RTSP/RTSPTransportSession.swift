import Foundation

/// Pure transport `SETUP` handler for a binary-plist type-96 audio stream.
///
/// Given a `SETUP` whose body is a plist dictionary with exactly one `streams`
/// dictionary carrying `type == 96`, answers status 200 with a `Session`
/// header, a `Transport` header built from the injected server ports, and a
/// binary-plist body echoing the stream with the server's data + control ports
/// replacing any client ports. Anything else is invalid (status 400, no
/// `Session`). No socket, no I/O, no router.
struct RTSPTransportSession {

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

    /// Handles one binary-plist `SETUP` request.
    func handleSetup(_ request: RTSPRequest) -> Result {
        guard let parsed = Self.parseSingleType96Stream(from: request.body) else {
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

        return Result(
            status: 200,
            headers: [
                Self.sessionHeader: String(Self.sessionID),
                Self.transportHeader: transport,
            ],
            body: body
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
}
