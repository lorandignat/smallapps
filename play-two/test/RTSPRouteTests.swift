import CryptoKit
import Darwin
import Foundation
import Network
import XCTest
@testable import PlayTwo

/// RTSP routing on the AirPlay port (TASK-024).
///
/// The router is installed as the connection handler on an ephemeral port.
/// RTSP requests are detected by request-line protocol token and routed to
/// RTSP handlers; HTTP/1.1 requests still reach the HAP server unchanged.
final class RTSPRouteTests: XCTestCase {

    // MARK: - Criterion 1

    func testOptionsRequestGetsRTSP200WithCSeq() throws {
        let (listener, connection) = try startRouter()

        let response = try send(
            "OPTIONS * RTSP/1.0\r\nCSeq: 7\r\n\r\n",
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(
            text.hasPrefix("RTSP/1.0 200 OK\r\n"),
            "RTSP OPTIONS must answer RTSP/1.0 200 OK, got: \(text)"
        )
        XCTAssertTrue(
            text.contains("CSeq: 7\r\n"),
            "RTSP OPTIONS response must echo CSeq: 7, got: \(text)"
        )
    }

    // MARK: - Criterion 2

    func testHTTPInfoRequestStillReachesHAPServer() throws {
        let (listener, connection) = try startRouter()

        let response = try send(
            "GET /info HTTP/1.1\r\nContent-Length: 0\r\n\r\n",
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(
            text.contains("HTTP/1.1 200"),
            "HTTP/1.1 GET /info must still answer 200, got: \(text)"
        )
        XCTAssertTrue(
            text.contains("\"category\": \"speaker\""),
            "HTTP/1.1 GET /info must preserve the HAP info body, got: \(text)"
        )
    }

    func testFairPlaySessionRunsSetupHandshakeAndKeyDecryptOnConnection() throws {
        let (listener, connection) = try startRouter()

        var setup = Data(count: 16)
        setup[4] = 0x03
        setup[14] = 0x00
        let setupResponse = try exchange(
            rtspRequest(method: "POST", target: "/fp-setup", cseq: 1, body: setup),
            over: connection
        )
        XCTAssertTrue(String(decoding: setupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))
        XCTAssertEqual(responseBody(setupResponse).count, 142)

        var handshake = Data(count: 164)
        handshake[4] = 0x03
        let handshakeResponse = try exchange(
            rtspRequest(method: "POST", target: "/fp-setup", cseq: 2, body: handshake),
            over: connection
        )
        XCTAssertTrue(String(decoding: handshakeResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))
        XCTAssertEqual(responseBody(handshakeResponse).count, 32)

        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["ekey": Data(count: 72)],
            format: .binary,
            options: 0
        )
        let keySetupResponse = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 3, body: plist),
            over: connection
        )
        XCTAssertTrue(
            String(decoding: keySetupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 501 Not Implemented\r\n"),
            "The key should be decrypted before the router reports that stream transport is not implemented"
        )

        connection.cancel()
        stop(listener)
    }

    // MARK: - TASK-051 plist SETUP routing

    func testType96PlistSetupWithoutEkeyAnswers200WithSession() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        let body = try binaryPlist([
            "streams": [["type": 96, "shk": Data(repeating: 0x5A, count: 32)]]
        ])
        let response = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 4, body: body),
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("RTSP/1.0 200 OK\r\n"), "type-96 plist SETUP must answer 200 OK")
        XCTAssertTrue(
            text.contains("Session: \(RTSPTransportSession.sessionID)\r\n"),
            "type-96 plist SETUP must answer Session: \(RTSPTransportSession.sessionID)"
        )
        XCTAssertTrue(text.contains("Content-Length: "), "response must carry Content-Length")
    }

    func testStreamEkey72BytePlistSetupAnswers501FairPlayUnchanged() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        var setup = Data(count: 16)
        setup[4] = 0x03
        setup[14] = 0x00
        let setupResponse = try exchange(
            rtspRequest(method: "POST", target: "/fp-setup", cseq: 1, body: setup),
            over: connection
        )
        XCTAssertTrue(String(decoding: setupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))

        var handshake = Data(count: 164)
        handshake[4] = 0x03
        let handshakeResponse = try exchange(
            rtspRequest(method: "POST", target: "/fp-setup", cseq: 2, body: handshake),
            over: connection
        )
        XCTAssertTrue(String(decoding: handshakeResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))

        let plist = try binaryPlist(["streams": [["ekey": Data(count: 72)]]])
        let keySetupResponse = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 3, body: plist),
            over: connection
        )
        stop(listener)

        XCTAssertTrue(
            String(decoding: keySetupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 501 Not Implemented\r\n"),
            "stream ekey SETUP must reach handleFairPlaySetup unchanged, got: \(String(decoding: keySetupResponse, as: UTF8.self))"
        )
    }

    func testSetupWithBodyThatIsNeitherPlistNorEkeyAnswers400NotCrash() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        let response = try exchange(
            rtspRequest(
                method: "SETUP",
                target: "rtsp://127.0.0.1/stream",
                cseq: 5,
                body: Data("definitely not a plist".utf8)
            ),
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("RTSP/1.0 400 Bad Request\r\n"), "invalid SETUP must answer 400, got: \(text)")
        XCTAssertFalse(text.contains("Session: "), "invalid SETUP must not carry Session, got: \(text)")
    }

    func testEkeyKeyWithInvalidShapeStillRoutesFairPlayNotTransport() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        let body = try binaryPlist([
            "ekey": "not key material",
            "streams": [["type": 96]],
        ])
        let response = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 6, body: body),
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(
            text.hasPrefix("RTSP/1.0 400 Bad Request\r\n"),
            "ekey key presence must route FairPlay, which rejects invalid shape; got: \(text)"
        )
        XCTAssertFalse(text.contains("Session: \(RTSPTransportSession.sessionID)"), "must not reach transport, got: \(text)")
    }

    func testEkeyKeyWithInvalidShapeInStreamStillRoutesFairPlayNotTransport() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        let body = try binaryPlist(["streams": [["type": 96, "ekey": 42]]])
        let response = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 7, body: body),
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("RTSP/1.0 400 Bad Request\r\n"), "stream ekey key presence routes FairPlay, got: \(text)")
        XCTAssertFalse(text.contains("Session: \(RTSPTransportSession.sessionID)"), "must not reach transport, got: \(text)")
    }

    // MARK: - TASK-055 session and parameter methods

    func testRecordAfterPlistSetupAnswers200WithSession() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        let setupResponse = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 4, body: try transportSetupBody()),
            over: connection
        )
        XCTAssertTrue(
            String(decoding: setupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"),
            "SETUP must establish the session before RECORD"
        )

        let recordResponse = try exchange(
            rtspRequest(method: "RECORD", target: "rtsp://127.0.0.1/stream", cseq: 5, body: Data()),
            over: connection
        )
        stop(listener)

        let text = String(decoding: recordResponse, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("RTSP/1.0 200 OK\r\n"), "RECORD after SETUP must answer 200 OK, got: \(text)")
        XCTAssertTrue(
            text.contains("Session: \(RTSPTransportSession.sessionID)\r\n"),
            "RECORD must carry Session: \(RTSPTransportSession.sessionID), got: \(text)"
        )
    }

    func testGetParameterAfterPlistSetupAnswers200WithVolumePlist() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        let setupResponse = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 4, body: try transportSetupBody()),
            over: connection
        )
        XCTAssertTrue(
            String(decoding: setupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"),
            "SETUP must establish the session before GET_PARAMETER"
        )

        let response = try exchange(
            rtspRequest(method: "GET_PARAMETER", target: "rtsp://127.0.0.1/stream", cseq: 5, body: Data()),
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(
            text.hasPrefix("RTSP/1.0 200 OK\r\n"),
            "GET_PARAMETER after SETUP must answer 200 OK, got: \(text)"
        )

        var format = PropertyListSerialization.PropertyListFormat.xml
        let plist = try PropertyListSerialization.propertyList(from: responseBody(response), format: &format)
        XCTAssertEqual(format, .binary, "GET_PARAMETER body must be a binary plist")
        let root = try XCTUnwrap(plist as? [String: Any], "GET_PARAMETER body must be a dictionary")
        XCTAssertNotNil(root["volume"], "GET_PARAMETER body must carry a volume key, got: \(root.keys.sorted())")
    }

    func testRecordAfterTeardownAnswers454() throws {
        let (listener, connection) = try startRouter()
        defer { connection.cancel() }

        let setupResponse = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 4, body: try transportSetupBody()),
            over: connection
        )
        XCTAssertTrue(String(decoding: setupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))
        let recordResponse = try exchange(
            rtspRequest(method: "RECORD", target: "rtsp://127.0.0.1/stream", cseq: 5, body: Data()),
            over: connection
        )
        XCTAssertTrue(String(decoding: recordResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))
        let teardownResponse = try exchange(
            rtspRequest(method: "TEARDOWN", target: "rtsp://127.0.0.1/stream", cseq: 6, body: Data()),
            over: connection
        )
        XCTAssertTrue(String(decoding: teardownResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))

        let recordAfterTeardown = try exchange(
            rtspRequest(method: "RECORD", target: "rtsp://127.0.0.1/stream", cseq: 7, body: Data()),
            over: connection
        )
        stop(listener)

        let text = String(decoding: recordAfterTeardown, as: UTF8.self)
        XCTAssertTrue(
            text.hasPrefix("RTSP/1.0 454 Session Not Found\r\n"),
            "RECORD after TEARDOWN must answer 454 Session Not Found, got: \(text)"
        )
    }

    // MARK: - TASK-058 stream pipeline lifecycle

    func testSetupThenRecordStartsInjectedPipelineOnceWithKeyAndPorts() throws {
        let spy = PipelineSpy()
        let (listener, connection) = try startRouter(streamPipelineFactory: spy.make)
        defer { connection.cancel() }

        let setupResponse = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 4, body: try transportSetupBody()),
            over: connection
        )
        XCTAssertTrue(String(decoding: setupResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))
        let recordResponse = try exchange(
            rtspRequest(method: "RECORD", target: "rtsp://127.0.0.1/stream", cseq: 5, body: Data()),
            over: connection
        )
        stop(listener)

        XCTAssertTrue(String(decoding: recordResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))
        XCTAssertEqual(spy.startCount, 1, "RECORD must start the injected pipeline once")
        XCTAssertEqual(spy.createdKeys, [try PayloadKey(bytes: Data(repeating: 0x5A, count: 32))])
        XCTAssertEqual(spy.createdPorts.first?.0, 6000)
        XCTAssertEqual(spy.createdPorts.first?.1, 6001)
        XCTAssertEqual(spy.createdPorts.first?.2, 6002)
    }

    func testSecondTeardownAnswers454AndDoesNotStopPipelineAgain() throws {
        let spy = PipelineSpy()
        let (listener, connection) = try startRouter(streamPipelineFactory: spy.make)
        defer { connection.cancel() }

        _ = try exchange(
            rtspRequest(method: "SETUP", target: "rtsp://127.0.0.1/stream", cseq: 4, body: try transportSetupBody()),
            over: connection
        )
        _ = try exchange(
            rtspRequest(method: "RECORD", target: "rtsp://127.0.0.1/stream", cseq: 5, body: Data()),
            over: connection
        )
        let teardownResponse = try exchange(
            rtspRequest(method: "TEARDOWN", target: "rtsp://127.0.0.1/stream", cseq: 6, body: Data()),
            over: connection
        )
        XCTAssertTrue(String(decoding: teardownResponse, as: UTF8.self).hasPrefix("RTSP/1.0 200 OK\r\n"))
        XCTAssertEqual(spy.stopCount, 1, "TEARDOWN must stop the pipeline once")

        let secondTeardown = try exchange(
            rtspRequest(method: "TEARDOWN", target: "rtsp://127.0.0.1/stream", cseq: 7, body: Data()),
            over: connection
        )
        stop(listener)

        XCTAssertTrue(
            String(decoding: secondTeardown, as: UTF8.self).hasPrefix("RTSP/1.0 454 Session Not Found\r\n"),
            "a second TEARDOWN must answer 454, got: \(String(decoding: secondTeardown, as: UTF8.self))"
        )
        XCTAssertEqual(spy.stopCount, 1, "a second TEARDOWN must not stop the pipeline again")
    }

    func testRecordWithoutSetupAnswers454AndCreatesNoPipeline() throws {
        let spy = PipelineSpy()
        let (listener, connection) = try startRouter(streamPipelineFactory: spy.make)
        defer { connection.cancel() }

        let response = try exchange(
            rtspRequest(method: "RECORD", target: "rtsp://127.0.0.1/stream", cseq: 4, body: Data()),
            over: connection
        )
        stop(listener)

        XCTAssertTrue(
            String(decoding: response, as: UTF8.self).hasPrefix("RTSP/1.0 454 Session Not Found\r\n"),
            "RECORD without SETUP must answer 454, got: \(String(decoding: response, as: UTF8.self))"
        )
        XCTAssertEqual(spy.createCount, 0, "RECORD without SETUP must not create a pipeline")
        XCTAssertEqual(spy.startCount, 0)
    }

    // MARK: - HAP-secure RTSP

    func testPairVerifiedHAPSecureFramedOptionsReturnsSealedRTSPResponse() throws {
        let pairVerified = try makePairVerifiedServer()
        defer { pairVerified.store.delete() }
        let server = pairVerified.server
        let keys = pairVerified.keys

        let (listener, connection) = try startRouter(server: server)
        defer { connection.cancel() }

        let clientChannel = HAPSecureChannel(readKey: keys.writeKey, writeKey: keys.readKey)
        let request = Data("OPTIONS * RTSP/1.0\r\nCSeq: 9\r\n\r\n".utf8)
        let framedRequest = try clientChannel.seal(request)
        let framedResponse = try exchangeSecure(framedRequest, over: connection)
        let response = try clientChannel.open(framedResponse)
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(
            text.hasPrefix("RTSP/1.0 200 OK\r\n"),
            "HAP-framed OPTIONS must answer a sealed RTSP/1.0 200 OK, got: \(text)"
        )
        XCTAssertTrue(text.contains("CSeq: 9\r\n"), "sealed RTSP response must echo CSeq: 9, got: \(text)")
    }

    func testSameHAPFramedBytesWithoutControlKeysCancelWithoutResponse() throws {
        let pairVerified = try makePairVerifiedServer()
        defer { pairVerified.store.delete() }
        let keys = pairVerified.keys

        let senderChannel = HAPSecureChannel(readKey: keys.writeKey, writeKey: keys.readKey)
        let request = Data("OPTIONS * RTSP/1.0\r\nCSeq: 9\r\n\r\n".utf8)
        let framedRequest = try senderChannel.seal(request)

        let (listener, connection) = try startRouter()
        defer { connection.cancel() }
        try sendCancelledWithoutResponse(framedRequest, over: connection)
        stop(listener)
    }

    func testPairVerifiedServerStillAnswersUnframedPlaintextRTSP() throws {
        let pairVerified = try makePairVerifiedServer()
        defer { pairVerified.store.delete() }
        let (listener, connection) = try startRouter(server: pairVerified.server)
        defer { connection.cancel() }

        let response = try send(
            "OPTIONS * RTSP/1.0\r\nCSeq: 11\r\n\r\n",
            over: connection
        )
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("RTSP/1.0 200 OK\r\n"), "plaintext RTSP must remain available, got: \(text)")
        XCTAssertTrue(text.contains("CSeq: 11\r\n"), "plaintext RTSP response must echo CSeq, got: \(text)")
    }

    func testFreshRouterAnswersPlaintextHTTPInfo() throws {
        let (listener, connection) = try startRouter()

        let response = try send(
            "GET /info HTTP/1.1\r\nContent-Length: 0\r\n\r\n",
            over: connection
        )
        stop(listener)
        connection.cancel()

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(text.contains("HTTP/1.1 200"), "plaintext HTTP/1.1 GET /info must answer 200, got: \(text)")
    }

    func testHAPSecureFramedOptionsReassemblesAcrossChunks() throws {
        let pairVerified = try makePairVerifiedServer()
        defer { pairVerified.store.delete() }
        let keys = pairVerified.keys
        let (listener, connection) = try startRouter(server: pairVerified.server)
        defer { connection.cancel() }

        let clientChannel = HAPSecureChannel(readKey: keys.writeKey, writeKey: keys.readKey)
        let requestPrefix = "OPTIONS * RTSP/1.0\r\nCSeq: 9\r\nX-Pad: "
        let requestSuffix = "\r\n\r\n"
        let padCount = 8255 - requestPrefix.count - requestSuffix.count
        let request = Data((requestPrefix + String(repeating: "x", count: padCount) + requestSuffix).utf8)
        let framedRequest = try clientChannel.seal(request)
        let chunks = framedRequest.map { Data([$0]) }
        let framedResponse = try exchangeSecureChunks(chunks, over: connection)
        let response = try clientChannel.open(framedResponse)
        stop(listener)

        let text = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("RTSP/1.0 200 OK\r\n"), "chunked HAP frame must answer, got: \(text)")
        XCTAssertTrue(text.contains("CSeq: 9\r\n"), "chunked HAP response must echo CSeq, got: \(text)")
    }

    // MARK: - Live helpers

    /// Starts a router-backed listener on a free ephemeral port and returns a
    /// connected client connection. The router owns HTTP and RTSP dispatch.
    private func startRouter(
        server: HAPServer = HAPServer(),
        streamPipelineFactory: @escaping RTSPStreamPipelineFactory = RTSPStreamPipelineFactoryDefaults.noOp
    ) throws -> (NWListenerOwner, NWConnection) {
        let router = RTSPRouter(server: server, streamPipelineFactory: streamPipelineFactory)
        let listener = ReceiverListener(port: try freePort())
        listener.connectionHandler = router.handle

        let ready = expectation(description: "listener reports listening")
        let cancelled = expectation(description: "listener reports cancelled")
        listener.onStateChange = { state in
            switch state {
            case .listening:
                ready.fulfill()
            case .cancelled:
                cancelled.fulfill()
            default:
                break
            }
        }
        listener.start()
        wait(for: [ready], timeout: 5)

        let connection = NWConnection(host: "127.0.0.1", port: listener.port, using: .tcp)
        connection.start(queue: DispatchQueue.global(qos: .utility))
        return (NWListenerOwner(listener: listener, cancelled: cancelled), connection)
    }

    private func stop(_ owner: NWListenerOwner) {
        owner.listener.stop()
        wait(for: [owner.cancelled], timeout: 5)
    }

    /// Sends one request and reads through its Content-Length-delimited response.
    private func send(_ request: String, over connection: NWConnection) throws -> Data {
        let response = try exchange(Data(request.utf8), over: connection, isComplete: true)
        connection.cancel()
        return response
    }

    private func exchange(
        _ request: Data,
        over connection: NWConnection,
        isComplete: Bool = false
    ) throws -> Data {
        let semaphore = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var data = Data()
        var responseComplete = false

        func receiveMore() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { chunk, _, _, _ in
                lock.lock()
                if let chunk, !chunk.isEmpty {
                    data.append(chunk)
                }
                responseComplete = self.isCompleteRTSPResponse(data)
                let finished = responseComplete
                lock.unlock()
                if finished {
                    semaphore.signal()
                } else {
                    receiveMore()
                }
            }
        }
        receiveMore()

        connection.send(
            content: request,
            contentContext: .defaultMessage,
            isComplete: isComplete,
            completion: .contentProcessed { _ in }
        )

        XCTAssertEqual(
            semaphore.wait(timeout: .now() + 5),
            .success,
            "the router never answered the request"
        )
        lock.lock()
        defer { lock.unlock() }
        return data
    }

    /// Sends one HAP-framed request and reads one complete HAP-framed response.
    private func exchangeSecure(_ request: Data, over connection: NWConnection) throws -> Data {
        try exchangeSecureChunks([request], over: connection)
    }

    /// Sends HAP-framed request chunks in order and reads one complete HAP-framed response.
    private func exchangeSecureChunks(_ chunks: [Data], over connection: NWConnection) throws -> Data {
        let semaphore = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var data = Data()
        var responseComplete = false

        func receiveMore() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { chunk, _, _, _ in
                lock.lock()
                if let chunk, !chunk.isEmpty {
                    data.append(chunk)
                }
                responseComplete = self.completeHAPFrame(in: data) != nil
                let finished = responseComplete
                lock.unlock()
                if finished {
                    semaphore.signal()
                } else {
                    receiveMore()
                }
            }
        }
        receiveMore()

        for chunk in chunks {
            connection.send(
                content: chunk,
                contentContext: .defaultMessage,
                isComplete: false,
                completion: .contentProcessed { _ in }
            )
        }
        XCTAssertEqual(
            semaphore.wait(timeout: .now() + 5),
            .success,
            "the router never answered the HAP-framed request"
        )
        lock.lock()
        defer { lock.unlock() }
        return completeHAPFrame(in: data) ?? data
    }

    /// Returns the first complete `[2-byte LE length][ciphertext][16-byte tag]` frame.
    private func completeHAPFrame(in data: Data) -> Data? {
        guard data.count >= 2 else { return nil }
        let bytes = [UInt8](data)
        let bodyLength = Int(bytes[0]) | (Int(bytes[1]) << 8)
        let totalLength = bodyLength + 2
        guard data.count >= totalLength else { return nil }
        return Data(data.prefix(totalLength))
    }

    /// Asserts that `request` ends the connection without any response bytes.
    private func sendCancelledWithoutResponse(_ request: Data, over connection: NWConnection) throws {
        let semaphore = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var response = Data()
        var terminal = false

        func receiveMore() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { chunk, _, isComplete, error in
                lock.lock()
                if let chunk, !chunk.isEmpty {
                    response.append(chunk)
                }
                let hasResponse = !response.isEmpty
                let connectionEnded = isComplete || error != nil || chunk == nil
                terminal = hasResponse || connectionEnded
                let finished = terminal
                lock.unlock()
                if finished {
                    semaphore.signal()
                } else {
                    receiveMore()
                }
            }
        }
        receiveMore()

        connection.send(
            content: request,
            contentContext: .defaultMessage,
            isComplete: false,
            completion: .contentProcessed { _ in }
        )

        XCTAssertEqual(semaphore.wait(timeout: .now() + 5), .success, "connection was neither answered nor cancelled")
        lock.lock()
        defer { lock.unlock() }
        XCTAssertTrue(response.isEmpty, "no plaintext response may be sent for framed bytes without keys; got \(response)")
        XCTAssertTrue(terminal, "connection must be cancelled or closed")
    }

    /// Runs a real pair-verify exchange on a fresh server; returns matching
    /// controller-side keys derived from the same X25519 shared secret.
    private func makePairVerifiedServer() throws -> (
        server: HAPServer,
        keys: HAPSecureChannel.ControlKeys,
        store: HAPPairingStore
    ) {
        let salt = Data(repeating: 0x5A, count: 16)
        let store = HAPPairingStore(service: "com.lorand.playtwo.rtsp-secure.\(UUID().uuidString)")
        store.save(record: HAPPairingStore.Record(
            salt: salt,
            verifier: Data(repeating: 2, count: 384),
            paired: false
        ))
        let server = HAPServer(pairingStore: store)

        let ephemeral = Curve25519.KeyAgreement.PrivateKey()
        let clientA = ephemeral.publicKey.rawRepresentation
        let response1 = server.route(HAPServer.Request(
            method: "POST",
            path: "/pair-verify",
            body: TLV8.encode([TLV8Entry(type: 1, value: clientA)])
        ))
        XCTAssertEqual(response1.status, 200, "pair-verify request 1 must start a real exchange")
        let serverB: Data = try XCTUnwrap(
            TLV8.decode(response1.body)?.first(where: { $0.type == 2 })?.value,
            "pair-verify request 1 must return accessory ephemeral key"
        )

        var proofInput = Data()
        proofInput.append(contentsOf: clientA)
        proofInput.append(contentsOf: serverB)
        proofInput.append(contentsOf: AccessoryIdentity.shared.publicKey)
        proofInput.append(contentsOf: salt)
        let clientT = SRP.sha512(proofInput)

        let response2 = server.route(HAPServer.Request(
            method: "POST",
            path: "/pair-verify",
            body: TLV8.encode([TLV8Entry(type: 4, value: clientT)])
        ))
        XCTAssertEqual(response2.status, 200, "pair-verify request 2 must verify the real proof")

        let accessoryPublicKey = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: serverB)
        let sharedSecret = try ephemeral.sharedSecretFromKeyAgreement(with: accessoryPublicKey)
        let sharedSecretData = sharedSecret.withUnsafeBytes { Data($0) }
        let keys = HAPSecureChannel.deriveControlKeys(sharedSecret: sharedSecretData)
        let armedKeys = try XCTUnwrap(server.controlKeys, "server control keys must be armed after pair-verify")
        XCTAssertEqual(armedKeys, keys, "controller and accessory derive matching keys from pair-verify")

        return (server, keys, store)
    }

    private func binaryPlist(_ object: Any) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: object, format: .binary, options: 0)
    }

    /// Valid type-96 plist `SETUP` body that establishes a transport session.
    private func transportSetupBody() throws -> Data {
        try binaryPlist(["streams": [["type": 96, "shk": Data(repeating: 0x5A, count: 32)]]])
    }

    private func rtspRequest(method: String, target: String, cseq: Int, body: Data) -> Data {
        var request = Data(
            "\(method) \(target) RTSP/1.0\r\nCSeq: \(cseq)\r\nContent-Length: \(body.count)\r\n\r\n".utf8
        )
        request.append(body)
        return request
    }

    private func responseBody(_ response: Data) -> Data {
        guard let separator = response.range(of: Data([13, 10, 13, 10])) else { return Data() }
        return Data(response[separator.upperBound...])
    }

    private func isCompleteRTSPResponse(_ response: Data) -> Bool {
        guard let separator = response.range(of: Data([13, 10, 13, 10])) else { return false }
        let header = String(decoding: response[..<separator.lowerBound], as: UTF8.self)
        let contentLengthLine = header
            .components(separatedBy: "\r\n")
            .first(where: { $0.lowercased().hasPrefix("content-length:") })
        let contentLength: Int
        if let contentLengthLine {
            guard let parsedLength = Int(
                contentLengthLine.dropFirst("Content-Length:".count).trimmingCharacters(in: .whitespaces)
            ) else {
                return false
            }
            contentLength = parsedLength
        } else {
            contentLength = 0
        }
        return response.count >= separator.upperBound + contentLength
    }

    // MARK: - Port helper

    /// Asks the kernel for a free TCP port: bind port 0, read the assigned
    /// number, close. The number is then handed to `ReceiverListener(port:)`.
    private func freePort() throws -> NWEndpoint.Port {
        let descriptor = try streamSocket(family: AF_INET)
        defer { close(descriptor) }

        var address = ipv4Wildcard(port: 0)
        try bindAndListen(descriptor, ipv4: &address)
        return try boundPort(of: descriptor)
    }

    // MARK: - Socket helpers

    /// A TCP socket with `SO_REUSEADDR`, not yet bound or listening.
    private func streamSocket(family: Int32) throws -> Int32 {
        let descriptor = socket(family, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw SocketError(code: errno) }

        var reuse: Int32 = 1
        guard setsockopt(
            descriptor,
            SOL_SOCKET,
            SO_REUSEADDR,
            &reuse,
            socklen_t(MemoryLayout<Int32>.size)
        ) == 0 else {
            let code = errno
            close(descriptor)
            throw SocketError(code: code)
        }
        return descriptor
    }

    private func bindAndListen(_ descriptor: Int32, ipv4 address: inout sockaddr_in) throws {
        try withUnsafePointer(to: &address) { pointer in
            try pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                guard bind(descriptor, socketAddress, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0 else {
                    throw SocketError(code: errno)
                }
                guard listen(descriptor, 1) == 0 else {
                    throw SocketError(code: errno)
                }
            }
        }
    }

    /// The port a listening socket was bound to.
    private func boundPort(of descriptor: Int32) throws -> NWEndpoint.Port {
        var bound = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let result = withUnsafeMutablePointer(to: &bound) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                getsockname(descriptor, socketAddress, &length)
            }
        }
        guard result == 0 else { throw SocketError(code: errno) }
        return NWEndpoint.Port(rawValue: bound.sin_port.bigEndian)!
    }

    private func ipv4Wildcard(port: UInt16) -> sockaddr_in {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr = in_addr(s_addr: 0) // INADDR_ANY
        return address
    }
}

// MARK: - File-private types

/// Holds a listener and its cancelled expectation so tests can stop it
/// deterministically and release the port.
private struct NWListenerOwner {
    let listener: ReceiverListener
    let cancelled: XCTestExpectation
}

private struct SocketError: Error {
    let code: Int32
}

/// Thread-safe spy pipeline/factory for the router integration tests.
private final class PipelineSpy {
    private final class Pipeline: RTSPStreamPipeline {
        private let lock = NSLock()
        private var starts = 0
        private var stops = 0

        var startCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return starts
        }

        var stopCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return stops
        }

        func start() {
            lock.lock()
            starts += 1
            lock.unlock()
        }

        func stop() {
            lock.lock()
            stops += 1
            lock.unlock()
        }
    }

    private let pipeline = Pipeline()
    private let lock = NSLock()
    private var keys: [PayloadKey] = []
    private var ports: [(Int, Int, Int)] = []

    var startCount: Int { pipeline.startCount }
    var stopCount: Int { pipeline.stopCount }

    var createdKeys: [PayloadKey] {
        lock.lock()
        defer { lock.unlock() }
        return keys
    }

    var createdPorts: [(Int, Int, Int)] {
        lock.lock()
        defer { lock.unlock() }
        return ports
    }

    var createCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return keys.count
    }

    func make(
        _ payloadKey: PayloadKey,
        _ serverDataPort: Int,
        _ serverControlPort: Int,
        _ timingPort: Int
    ) -> RTSPStreamPipeline {
        lock.lock()
        keys.append(payloadKey)
        ports.append((serverDataPort, serverControlPort, timingPort))
        lock.unlock()
        return pipeline
    }
}

