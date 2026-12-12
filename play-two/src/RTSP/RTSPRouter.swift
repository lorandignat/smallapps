import Foundation
import Network

/// Routes connections on the AirPlay port by request-line protocol token.
///
/// RTSP/1.0 requests are answered by the RTSP handlers; HTTP/1.1 requests are
/// routed to the HAP server unchanged. Detection is based on the request-line
/// protocol token, not by port and not by trying HTTP first and falling back.
/// A request that is neither valid RTSP nor valid HTTP fails closed: the
/// connection is cancelled with no response, matching HAPServer behaviour for
/// unparsable input.
final class RTSPRouter {

    /// Per-connection state shared by the RTSP handlers. Exposed so tests can
    /// drive `responsePayload` without opening a network connection.
    final class ConnectionState {
        var fairPlaySession: PlayFairSession?
        var transportSession: RTSPTransportSession?
        var streamPipeline: RTSPStreamPipeline?
        var streamPipelineStarted = false
    }

    /// The HAP server that owns HTTP routes. HTTP requests are routed through
    /// it; its HTTP semantics are unchanged (DEC-018).
    let server: HAPServer

    /// Server transport ports injected into the per-connection
    /// `RTSPTransportSession`. No real ports are bound here.
    let transportServerPortProvider: RTSPTransportSession.ServerPortProvider

    /// Builds the stream pipeline after a successful `SETUP`. The default is
    /// the production receive/playback chain (TASK-060); tests inject spies.
    let streamPipelineFactory: RTSPStreamPipelineFactory

    private let queue = DispatchQueue(label: "com.lorand.playtwo.rtsp-router")

    init(
        server: HAPServer = HAPServer(),
        transportServerPortProvider: @escaping RTSPTransportSession.ServerPortProvider = { (6000, 6001, 6002) },
        streamPipelineFactory: @escaping RTSPStreamPipelineFactory = RTSPStreamPipelineFactoryDefaults.live
    ) {
        self.server = server
        self.transportServerPortProvider = transportServerPortProvider
        self.streamPipelineFactory = streamPipelineFactory
    }

    /// Handles one accepted connection: reads until the protocol can be
    /// determined from the request line, then dispatches. The connection is
    /// never read by anyone else; the router owns it for its lifetime.
    func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        var received = Data()
        func receiveMore() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, isComplete, error in
                guard error == nil else {
                    connection.cancel()
                    return
                }
                if let data, !data.isEmpty {
                    received.append(data)
                }
                if !received.isEmpty {
                    let detection = self.requestStartDetection(in: received)
                    if detection == .hap {
                        guard let controlKeys = self.server.controlKeys else {
                            connection.cancel()
                            return
                        }
                        self.handleSecureRTSP(
                            received: received,
                            on: connection,
                            isComplete: isComplete,
                            controlKeys: controlKeys
                        )
                        return
                    }
                    if self.server.controlKeys != nil, detection == .needMore {
                        if isComplete || data == nil {
                            connection.cancel()
                        } else {
                            receiveMore()
                        }
                        return
                    }
                }
                guard let lineEnd = self.requestLineEnd(in: received) else {
                    if isComplete || data == nil {
                        // No complete request line: neither valid RTSP nor valid HTTP.
                        connection.cancel()
                    } else {
                        receiveMore()
                    }
                    return
                }
                let lineData = received[..<lineEnd]
                guard let line = String(data: lineData, encoding: .utf8) else {
                    connection.cancel()
                    return
                }
                let parts = line.split(separator: " ", omittingEmptySubsequences: false)
                guard parts.count == 3 else {
                    connection.cancel()
                    return
                }
                let version = String(parts[2])
                if version == "RTSP/1.0" {
                    self.handleRTSP(received: received, on: connection, isComplete: isComplete)
                } else if version == "HTTP/1.1" {
                    self.handleHTTP(received: received, on: connection, isComplete: isComplete)
                } else {
                    // Unknown protocol token: fail closed.
                    connection.cancel()
                }
            }
        }
        receiveMore()
    }

    // MARK: - HAP-secure RTSP

    private func handleSecureRTSP(
        received initialReceived: Data,
        on connection: NWConnection,
        isComplete: Bool,
        controlKeys: HAPSecureChannel.ControlKeys
    ) {
        var rtspBuffer = Data()
        var complete = isComplete
        let state = ConnectionState()
        let channel = HAPSecureChannel(readKey: controlKeys.readKey, writeKey: controlKeys.writeKey)

        func readNextRequest() {
            if let frame = RTSPRequest.parseFrame(rtspBuffer) {
                rtspBuffer.removeSubrange(..<frame.consumedBytes)
                respondRTSP(to: frame.request, state: state, on: connection, secureChannel: channel) {
                    readNextRequest()
                }
                return
            }
            if complete {
                connection.cancel()
                return
            }
            receiveMore()
        }

        func consume(_ incoming: Data) {
            do {
                let plaintextChunks = try channel.openFrames(incoming)
                for plaintext in plaintextChunks {
                    rtspBuffer.append(plaintext)
                }
            } catch {
                connection.cancel()
                return
            }
            readNextRequest()
        }

        func receiveMore() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, done, error in
                guard error == nil else {
                    connection.cancel()
                    return
                }
                if let data, !data.isEmpty {
                    complete = done
                    consume(data)
                } else {
                    complete = done
                    consume(Data())
                }
            }
        }

        consume(initialReceived)
    }

    // MARK: - RTSP

    private func handleRTSP(received: Data, on connection: NWConnection, isComplete: Bool) {
        var buffer = received
        var complete = isComplete
        let state = ConnectionState()

        func readNextRequest() {
            if let frame = RTSPRequest.parseFrame(buffer) {
                buffer.removeSubrange(..<frame.consumedBytes)
                respondRTSP(to: frame.request, state: state, on: connection) {
                    if !buffer.isEmpty {
                        readNextRequest()
                    } else if complete {
                        connection.cancel()
                    } else {
                        receiveMore()
                    }
                }
                return
            }
            if complete {
                connection.cancel()
                return
            }
            receiveMore()
        }

        func receiveMore() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, done, error in
                guard error == nil else {
                    connection.cancel()
                    return
                }
                if let data, !data.isEmpty {
                    buffer.append(data)
                }
                complete = done
                if (done || data == nil) && data?.isEmpty != false {
                    connection.cancel()
                } else {
                    readNextRequest()
                }
            }
        }
        readNextRequest()
    }

    private func respondRTSP(
        to request: RTSPRequest,
        state: ConnectionState,
        on connection: NWConnection,
        secureChannel: HAPSecureChannel? = nil,
        completion: @escaping () -> Void
    ) {
        let payload = responsePayload(to: request, state: state)

        let response: Data
        if let secureChannel {
            do {
                response = try secureChannel.seal(payload)
            } catch {
                connection.cancel()
                return
            }
        } else {
            response = payload
        }

        connection.send(
            content: response,
            contentContext: .defaultMessage,
            isComplete: false,
            completion: .contentProcessed { error in
                guard error == nil else {
                    connection.cancel()
                    return
                }
                completion()
            }
        )
    }

    /// Builds the per-connection state used by the request handlers. Exposed
    /// so tests can drive `responsePayload` without a network connection.
    func makeConnectionState() -> ConnectionState {
        ConnectionState()
    }

    /// The unsealed response bytes for one request. Lifecycle side effects
    /// (`SETUP`/`RECORD`/`TEARDOWN` pipeline handling) happen here, so the
    /// socket-free tests see the same behaviour as a live connection.
    func responsePayload(to request: RTSPRequest, state: ConnectionState) -> Data {
        if request.method == "OPTIONS" {
            return RTSPResponse.options(for: request)
        } else if request.method == "POST", requestPath(for: request) == "/fp-setup" {
            return handleFairPlayPost(request, state: state)
        } else if request.method == "SETUP" {
            if Self.hasEkey(in: request.body) {
                return handleFairPlaySetup(request, state: state)
            } else {
                return handleTransportSetup(request, state: state)
            }
        } else if Self.transportMethods.contains(request.method) {
            return handleTransportDispatch(request, state: state)
        } else {
            return RTSPResponse.response(for: request, status: 501, reason: "Not Implemented")
        }
    }

    private func handleFairPlayPost(_ request: RTSPRequest, state: ConnectionState) -> Data {
        guard request.body.count == 16 || request.body.count == 164 else {
            return RTSPResponse.response(for: request, status: 400, reason: "Bad Request")
        }

        do {
            if state.fairPlaySession == nil {
                state.fairPlaySession = try PlayFairSession()
            }
            guard let session = state.fairPlaySession else {
                return RTSPResponse.response(for: request, status: 500, reason: "Internal Server Error")
            }

            let reply: Data
            if request.body.count == 16 {
                reply = try session.setup(request: request.body)
            } else {
                reply = try session.handshake(request: request.body)
            }
            return RTSPResponse.response(for: request, status: 200, reason: "OK", body: reply)
        } catch let error as PlayFairSession.Error {
            return fairPlayErrorResponse(error, for: request)
        } catch {
            return RTSPResponse.response(for: request, status: 500, reason: "Internal Server Error")
        }
    }

    private func handleTransportSetup(_ request: RTSPRequest, state: ConnectionState) -> Data {
        let session = transportSession(in: state)

        let result = session.handleSetup(request)
        if result.status == 200,
           let payloadKey = session.payloadKey,
           let ports = session.serverPorts {
            // A replacement SETUP starts a fresh pipeline; dispose any old one
            // first so a started pipeline is stopped exactly once.
            discardStreamPipeline(state: state)
            state.streamPipeline = streamPipelineFactory(payloadKey, ports.0, ports.1, ports.2)
            state.streamPipelineStarted = false
        } else {
            discardStreamPipeline(state: state)
        }

        let reason = result.status == 200 ? "OK" : "Bad Request"
        return RTSPResponse.response(
            for: request,
            status: result.status,
            reason: reason,
            body: result.body,
            headers: result.headers
        )
    }

    /// Stops (when started) and drops the current pipeline. Leaves the state at
    /// "no pipeline, not started" so a later `stop()` cannot run twice.
    private func discardStreamPipeline(state: ConnectionState) {
        if state.streamPipelineStarted {
            state.streamPipeline?.stop()
        }
        state.streamPipeline = nil
        state.streamPipelineStarted = false
    }

    /// The per-connection transport session, created on first use: the same
    /// instance serves `SETUP` and every later session method on this
    /// connection.
    private func transportSession(in state: ConnectionState) -> RTSPTransportSession {
        if let transportSession = state.transportSession {
            return transportSession
        }
        let transportSession = RTSPTransportSession(serverPortProvider: transportServerPortProvider)
        state.transportSession = transportSession
        return transportSession
    }

    /// Methods answered by the per-connection transport session. `POST
    /// /fp-setup` and the `ekey` `SETUP` path are handled separately and are
    /// deliberately absent.
    private static let transportMethods: Set<String> = [
        "RECORD", "PAUSE", "FLUSH", "TEARDOWN",
        "GET_PARAMETER", "SET_PARAMETER", "ANNOUNCE",
    ]

    /// Routes one session/parameter method to the transport session and
    /// renders its result. The session answers 454 for control methods before
    /// a successful plist `SETUP` (or after `TEARDOWN`).
    private func handleTransportDispatch(_ request: RTSPRequest, state: ConnectionState) -> Data {
        let result = transportSession(in: state).dispatch(method: request.method, request: request)

        if result.status == 200 {
            switch request.method {
            case "RECORD":
                // Repeated RECORD is a no-op: the pipeline starts only once.
                if let pipeline = state.streamPipeline, !state.streamPipelineStarted {
                    pipeline.start()
                    state.streamPipelineStarted = true
                }
            case "TEARDOWN":
                // The session answers 454 on a second TEARDOWN, so this runs at
                // most once per pipeline. Drop it either way to prevent a
                // second stop.
                if let pipeline = state.streamPipeline {
                    if state.streamPipelineStarted {
                        pipeline.stop()
                    }
                    state.streamPipeline = nil
                    state.streamPipelineStarted = false
                }
            default:
                break
            }
        }

        let reason: String
        switch result.status {
        case 200:
            reason = "OK"
        case 454:
            reason = "Session Not Found"
        default:
            reason = "Bad Request"
        }
        return RTSPResponse.response(
            for: request,
            status: result.status,
            reason: reason,
            body: result.body,
            headers: result.headers
        )
    }

    /// `SETUP` classification only: `true` when the body is a plist dictionary
    /// carrying an `ekey` key at top level or in any stream dictionary. Key
    /// presence alone routes FairPlay; value shape is not inspected. Non-plist
    /// bodies carry no `ekey`. No key material is read; `handleFairPlaySetup`
    /// re-checks shape before use.
    private static func hasEkey(in body: Data) -> Bool {
        guard !body.isEmpty else { return false }
        guard let plist = try? PropertyListSerialization.propertyList(
            from: body,
            format: nil
        ) else { return false }
        guard let dict = plist as? [String: Any] else { return false }

        if dict["ekey"] != nil { return true }

        if let streams = dict["streams"] as? [Any] {
            for stream in streams {
                if let streamDict = stream as? [String: Any], streamDict["ekey"] != nil {
                    return true
                }
            }
        }
        return false
    }

    private func handleFairPlaySetup(_ request: RTSPRequest, state: ConnectionState) -> Data {
        guard let encryptedKey = FairPlaySetup.encryptedKeyMaterial(from: request) else {
            return RTSPResponse.response(for: request, status: 400, reason: "Bad Request")
        }
        guard let session = state.fairPlaySession else {
            return fairPlayErrorResponse(.setupRequired, for: request)
        }

        do {
            _ = try session.decrypt(input: encryptedKey)
            // FairPlay key handling is complete, but RTSP stream transport and
            // audio output are not yet implemented.
            return RTSPResponse.response(for: request, status: 501, reason: "Not Implemented")
        } catch let error as PlayFairSession.Error {
            return fairPlayErrorResponse(error, for: request)
        } catch {
            return RTSPResponse.response(for: request, status: 500, reason: "Internal Server Error")
        }
    }

    private func fairPlayErrorResponse(_ error: PlayFairSession.Error, for request: RTSPRequest) -> Data {
        switch error {
        case .initializationFailed, .operationFailed:
            return RTSPResponse.response(for: request, status: 500, reason: "Internal Server Error")
        case .invalidRequestLength, .unsupportedVersion, .invalidSetupMode, .setupRequired, .handshakeRequired:
            return RTSPResponse.response(for: request, status: 400, reason: "Bad Request")
        }
    }

    private func requestPath(for request: RTSPRequest) -> String {
        URLComponents(string: request.target)?.path ?? request.target
    }

    // MARK: - HTTP

    private func handleHTTP(received: Data, on connection: NWConnection, isComplete: Bool) {
        var buffer = received
        var complete = isComplete
        func readUntilParsed() {
            if let request = HAPServer.parse(buffer) {
                sendHTTPResponse(for: request, on: connection)
                return
            }
            if complete {
                connection.cancel()
                return
            }
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, done, error in
                guard error == nil else {
                    connection.cancel()
                    return
                }
                if let data, !data.isEmpty {
                    buffer.append(data)
                }
                complete = done
                if let request = HAPServer.parse(buffer) {
                    self.sendHTTPResponse(for: request, on: connection)
                } else if done || data == nil {
                    connection.cancel()
                } else {
                    readUntilParsed()
                }
            }
        }
        // The first chunk may already contain a complete HTTP request.
        readUntilParsed()
    }

    private func sendHTTPResponse(for request: HAPServer.Request, on connection: NWConnection) {
        let response = server.route(request)
        let phrase: String
        switch response.status {
        case 200:
            phrase = "OK"
        case 400:
            phrase = "Bad Request"
        default:
            phrase = "Not Found"
        }
        var head = "HTTP/1.1 \(response.status) \(phrase)\r\n"
        head += "Content-Length: \(response.body.count)\r\n\r\n"
        var payload = Data(head.utf8)
        payload.append(response.body)
        connection.send(
            content: payload,
            contentContext: .defaultMessage,
            isComplete: true,
            completion: .contentProcessed { _ in
                connection.cancel()
            }
        )
    }

    // MARK: - Request line

    /// What can be told about a request start from the bytes received so far.
    private enum RequestStartDetection {
        case needMore
        case plaintext
        case hap
        case invalid
    }

    /// Classifies a request start, including a plausible HAP secure frame. The
    /// two-byte little-endian length includes the ciphertext and 16-byte tag,
    /// matching `HAPSecureChannel`.
    private func requestStartDetection(in data: Data) -> RequestStartDetection {
        let bytes = [UInt8](data)
        guard !bytes.isEmpty else { return .needMore }

        let hapCandidate: Bool
        if bytes.count >= 2 {
            let bodyLength = Int(bytes[0]) | (Int(bytes[1]) << 8)
            let totalLength = bodyLength + 2
            hapCandidate = bodyLength >= 16 && totalLength <= 1_048_576
        } else {
            hapCandidate = false
        }

        var index = 0
        while index < bytes.count {
            let byte = bytes[index]

            if byte == 0x0D { // CR
                guard index + 1 < bytes.count else { return .needMore }
                guard bytes[index + 1] == 0x0A else { return hapCandidate ? .hap : .invalid } // LF
                let line = String(decoding: bytes[..<index], as: UTF8.self)
                return plaintextRequestLineDetection(line: line, hapCandidate: hapCandidate)
            }
            if byte == 0x0A { return hapCandidate ? .hap : .invalid } // bare LF
            if byte < 0x20 || byte > 0x7E { return hapCandidate ? .hap : .invalid }

            index += 1
        }

        return .needMore
    }

    /// Checks a complete first line once its `\r\n` terminator has arrived.
    private func plaintextRequestLineDetection(line: String, hapCandidate: Bool) -> RequestStartDetection {
        let parts = line.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return hapCandidate ? .hap : .invalid }
        let version = String(parts[2])
        if version == "RTSP/1.0" || version == "HTTP/1.1" { return .plaintext }
        return hapCandidate ? .hap : .invalid
    }

    /// The index of the first `\r\n` in `data`, or nil when no complete line
    /// is present yet. Detection uses the request line only.
    private func requestLineEnd(in data: Data) -> Int? {
        guard data.count >= 2 else { return nil }
        for index in 0..<(data.count - 1) {
            if data[index] == 0x0D, data[index + 1] == 0x0A {
                return index
            }
        }
        return nil
    }
}
