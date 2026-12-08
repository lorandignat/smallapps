import Foundation
import XCTest
@testable import PlayTwo

/// TASK-050 — answer binary-plist `SETUP` with `Transport`/`Session`.
///
/// Pure handler: one type-96 stream in, status + headers + binary-plist echo
/// out. No router, no sockets, no FairPlay.
final class RTSPTransportSessionTests: XCTestCase {

    /// Synthetic test key; never printed.
    private let shk = Data(repeating: 0x5A, count: 32)

    // MARK: - Criterion 1: status 200, Session, Transport from injected ports

    func testType96SetupAnswers200WithSessionAndTransportFromProvider() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist([
            "streams": [
                ["type": 96, "shk": shk, "dataPort": 5000, "controlPort": 5001]
            ]
        ])

        let result = session.handleSetup(setupRequest(body: body))

        XCTAssertEqual(result.status, 200)
        XCTAssertEqual(result.headers["Session"], "1")
        XCTAssertEqual(RTSPTransportSession.sessionID, 1)

        let transport = try XCTUnwrap(result.headers["Transport"], "Transport header must be present")
        XCTAssertTrue(transport.contains("server_port=6000"), "Transport must contain server_port=6000, got: \(transport)")
        XCTAssertTrue(transport.contains("control_port=6001"), "Transport must contain control_port=6001, got: \(transport)")
        XCTAssertTrue(transport.contains("timing_port=6002"), "Transport must contain timing_port=6002, got: \(transport)")
    }

    func testSessionAndTransportRenderThroughRTSPResponse() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist(["streams": [["type": 96, "shk": shk]]])
        let request = setupRequest(body: body, cseq: 9)

        let result = session.handleSetup(request)
        let rendered = RTSPResponse.response(
            for: request,
            status: result.status,
            reason: "OK",
            body: result.body,
            headers: result.headers
        )
        let text = String(decoding: rendered.prefix(rendered.count - result.body.count), as: UTF8.self)

        XCTAssertTrue(text.hasPrefix("RTSP/1.0 200 OK\r\n"), "got: \(text)")
        XCTAssertTrue(text.contains("CSeq: 9\r\n"), "got: \(text)")
        XCTAssertTrue(text.contains("Session: 1\r\n"), "got: \(text)")
        XCTAssertTrue(text.contains("Transport: RTP/AVP/UDP;unicast;server_port=6000;control_port=6001;timing_port=6002\r\n"), "got: \(text)")
        XCTAssertTrue(text.contains("Content-Length: \(result.body.count)\r\n"), "got: \(text)")
        XCTAssertTrue(text.hasSuffix("\r\n\r\n"), "got: \(text)")
    }

    // MARK: - TASK-052: 32-byte `shk` payload key

    func testType96SetupExposes32BytePayloadKeyFromType96Stream() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let keyData = Data((0..<32).map { UInt8($0) })
        let body = try binaryPlist(["streams": [["type": 96, "shk": keyData]]])

        let result = session.handleSetup(setupRequest(body: body))

        XCTAssertEqual(result.status, 200)
        let key = try XCTUnwrap(session.payloadKey)
        XCTAssertTrue(key.bytes == keyData, "session payload key must preserve all 32 bytes")
    }

    func testType96SetupAccepts32BytePayloadKeyAtTopLevel() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let keyData = Data(repeating: 0xA5, count: 32)
        let body = try binaryPlist([
            "shk": keyData,
            "streams": [["type": 96]],
        ])

        let result = session.handleSetup(setupRequest(body: body))

        XCTAssertEqual(result.status, 200)
        XCTAssertTrue(session.payloadKey?.bytes == keyData, "top-level shk must supply the payload key")
    }

    func testTopLevelPayloadKeyIsUsedBeforeType96StreamPayloadKey() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let topLevelKey = Data(repeating: 0x11, count: 32)
        let streamKey = Data(repeating: 0x22, count: 32)
        let body = try binaryPlist([
            "shk": topLevelKey,
            "streams": [["type": 96, "shk": streamKey]],
        ])

        let result = session.handleSetup(setupRequest(body: body))

        XCTAssertEqual(result.status, 200)
        XCTAssertTrue(session.payloadKey?.bytes == topLevelKey, "top-level shk takes precedence")
        XCTAssertFalse(session.payloadKey?.bytes == streamKey, "stream shk must not replace top-level shk")
    }

    func testMissingShkIsInvalidAndStoresNoPayloadKey() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist(["streams": [["type": 96]]])

        let result = session.handleSetup(setupRequest(body: body))

        assertInvalid(result)
        XCTAssertNil(session.payloadKey)
    }

    func testWrongLengthShkIsInvalidAndStoresNoPayloadKey() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let invalidLengths = [16, 31, 33]
        let validKey = Data(repeating: 0x5A, count: 32)
        let validBody = try binaryPlist(["streams": [["type": 96, "shk": validKey]]])
        XCTAssertEqual(session.handleSetup(setupRequest(body: validBody)).status, 200)

        for length in invalidLengths {
            let body = try binaryPlist([
                "streams": [["type": 96, "shk": Data(repeating: 0x5A, count: length)]]
            ])

            let result = session.handleSetup(setupRequest(body: body))

            assertInvalid(result)
            XCTAssertNil(session.payloadKey, "wrong-length shk must clear any prior key; length=\(length)")
        }
    }

    func testNonDataShkIsInvalidAndStoresNoPayloadKey() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let invalidValues: [Any] = [
            "not key material",
            32,
            true,
            [UInt8](repeating: 0, count: 32),
            [String](repeating: "x", count: 32),
        ]

        for value in invalidValues {
            let body = try binaryPlist(["streams": [["type": 96, "shk": value]]])

            let result = session.handleSetup(setupRequest(body: body))

            assertInvalid(result)
            XCTAssertNil(session.payloadKey)
        }
    }

    func testInvalidShkClearsPreviouslyStoredPayloadKey() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let validKey = Data(repeating: 0x5A, count: 32)
        let validBody = try binaryPlist(["streams": [["type": 96, "shk": validKey]]])
        XCTAssertEqual(session.handleSetup(setupRequest(body: validBody)).status, 200)
        XCTAssertNotNil(session.payloadKey)

        let invalidBodies: [Data] = [
            Data(),
            try binaryPlist(["streams": [["type": 95, "shk": validKey]]]),
            try binaryPlist(["streams": [["type": 96]]]),
            try binaryPlist(["streams": [["type": 96, "shk": Data(count: 16)]]]),
            try binaryPlist(["streams": [["type": 96, "shk": Data(count: 33)]]]),
            try binaryPlist(["streams": [["type": 96, "shk": "not key material"]]]),
        ]

        for body in invalidBodies {
            let result = session.handleSetup(setupRequest(body: body))
            assertInvalid(result)
            XCTAssertNil(session.payloadKey)
        }
    }

    // MARK: - Criterion 2: reply body echoes type-96 stream with server ports

    func testReplyBodyEchoesType96StreamWithServerDataAndControlPorts() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist([
            "streams": [
                ["type": 96, "shk": shk, "dataPort": 5000, "controlPort": 5001]
            ]
        ])

        let result = session.handleSetup(setupRequest(body: body))

        var format = PropertyListSerialization.PropertyListFormat.xml
        let plist = try PropertyListSerialization.propertyList(from: result.body, format: &format)
        XCTAssertEqual(format, .binary, "reply body must be a binary plist")

        let root = try XCTUnwrap(plist as? [String: Any], "reply root must be a dictionary")
        let streams = try XCTUnwrap(root["streams"] as? [[String: Any]], "reply must carry a streams array")
        XCTAssertEqual(streams.count, 1, "exactly one stream is echoed")

        let stream = try XCTUnwrap(streams.first)
        XCTAssertEqual(stream["type"] as? Int, 96, "type-96 preserved")
        XCTAssertEqual(stream["dataPort"] as? Int, 6000, "server data port replaces client dataPort 5000")
        XCTAssertEqual(stream["controlPort"] as? Int, 6001, "server control port replaces client controlPort 5001")

        // Nothing extra: only the original keys plus server data/control ports.
        XCTAssertEqual(
            Set(stream.keys),
            Set(["type", "shk", "dataPort", "controlPort"]),
            "no extra fields in the echoed stream, got: \(stream.keys.sorted())"
        )
        XCTAssertEqual(Set(root.keys), Set(["streams"]), "no extra root fields, got: \(root.keys.sorted())")
    }

    func testReplyBodySuppliesServerPortsWhenClientPortsAbsent() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist(["streams": [["type": 96, "shk": shk]]])

        let result = session.handleSetup(setupRequest(body: body))

        let plist = try PropertyListSerialization.propertyList(from: result.body, format: nil)
        let root = try XCTUnwrap(plist as? [String: Any])
        let streams = try XCTUnwrap(root["streams"] as? [[String: Any]])
        let stream = try XCTUnwrap(streams.first)
        XCTAssertEqual(stream["type"] as? Int, 96)
        XCTAssertEqual(stream["dataPort"] as? Int, 6000)
        XCTAssertEqual(stream["controlPort"] as? Int, 6001)
    }

    // MARK: - Criterion 3: invalid bodies → 400, no Session

    func testEmptyBodyIsInvalid() {
        let session = RTSPTransportSession { (6000, 6001, 6002) }

        let result = session.handleSetup(setupRequest(body: Data()))

        assertInvalid(result)
    }

    func testNonPlistBodyIsInvalid() {
        let session = RTSPTransportSession { (6000, 6001, 6002) }

        let result = session.handleSetup(setupRequest(body: Data("not a plist".utf8)))

        assertInvalid(result)
    }

    func testNoType96StreamIsInvalid() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let noType96Bodies: [Data] = [
            try binaryPlist(["streams": []]),
            try binaryPlist(["streams": [["type": 95]]]),
            try binaryPlist(["streams": [["type": 95], ["type": 96, "shk": shk, "dataPort": 1, "controlPort": 2]]]),
            try binaryPlist(["streams": [["type": 96, "shk": shk], ["type": 96, "shk": shk]]]),
            try binaryPlist(["streams": [["type": 96, "shk": shk], "not a dictionary"]]),
            try binaryPlist(["streams": ["not a dictionary"]]),
            try binaryPlist(["streams": ["type": 96, "shk": shk]]),
            try binaryPlist(["type": 96, "shk": shk]),
            try binaryPlist(["ekey": Data(count: 72)]), // legacy FairPlay SETUP
        ]

        for body in noType96Bodies {
            let result = session.handleSetup(setupRequest(body: body))
            assertInvalid(result)
        }
    }

    func testMalformedDataPortOrControlPortWhenPresentIsInvalid() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let bodies: [Data] = [
            try binaryPlist(["streams": [["type": 96, "shk": shk, "dataPort": "5000"]]]),
            try binaryPlist(["streams": [["type": 96, "shk": shk, "controlPort": "5001"]]]),
            try binaryPlist(["streams": [["type": 96, "shk": shk, "dataPort": 5000.5]]]),
            try binaryPlist(["streams": [["type": 96, "shk": shk, "controlPort": true]]]),
        ]

        for body in bodies {
            let result = session.handleSetup(setupRequest(body: body))
            assertInvalid(result)
        }
    }

    func testProviderIsOnlyCalledForValidType96Setup() throws {
        var providerCalls = 0
        let session = RTSPTransportSession {
            providerCalls += 1
            return (6000, 6001, 6002)
        }

        _ = session.handleSetup(setupRequest(body: Data()))
        _ = session.handleSetup(setupRequest(body: try binaryPlist(["streams": [["type": 95]]])))
        XCTAssertEqual(providerCalls, 0)

        let valid = try binaryPlist(["streams": [["type": 96, "shk": shk]]])
        _ = session.handleSetup(setupRequest(body: valid))
        XCTAssertEqual(providerCalls, 1)
    }

    func testRTSPResponseHeadersDefaultKeepsExistingCallers() {
        let request = setupRequest(body: Data(), cseq: 4)

        let rendered = RTSPResponse.response(for: request, status: 501, reason: "Not Implemented")
        let text = String(decoding: rendered, as: UTF8.self)

        XCTAssertEqual(text, "RTSP/1.0 501 Not Implemented\r\nCSeq: 4\r\nContent-Length: 0\r\n\r\n")
    }

    // MARK: - Strict integer type validation

    func testStrictIntegerAcceptsIntegerZeroOne5000MaxMinusOneAnd96() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let acceptedIntegers = [0, 1, 5000, Int.max, -1, 96]

        let type96 = try binaryPlist(["streams": [["type": 96, "shk": shk]]])
        XCTAssertEqual(session.handleSetup(setupRequest(body: type96)).status, 200, "integer type 96 must be accepted")

        for integer in acceptedIntegers {
            let dataPortBody = try binaryPlist(["streams": [["type": 96, "shk": shk, "dataPort": integer]]])
            XCTAssertEqual(
                session.handleSetup(setupRequest(body: dataPortBody)).status,
                200,
                "integer dataPort \(integer) must be accepted"
            )

            let controlPortBody = try binaryPlist(["streams": [["type": 96, "shk": shk, "controlPort": integer]]])
            XCTAssertEqual(
                session.handleSetup(setupRequest(body: controlPortBody)).status,
                200,
                "integer controlPort \(integer) must be accepted"
            )
        }
    }

    func testStrictIntegerRejectsIntegerValuedRealsForTypeDataPortControlPort() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let rejectedReals: [Double] = [0.0, 1.0, 96.0, 5000.0, 5000.5]

        let type96Real = try binaryPlist(["streams": [["type": 96.0]]])
        assertInvalid(session.handleSetup(setupRequest(body: type96Real)))

        for real in rejectedReals {
            let dataPortBody = try binaryPlist(["streams": [["type": 96, "shk": shk, "dataPort": real]]])
            assertInvalid(session.handleSetup(setupRequest(body: dataPortBody)))

            let controlPortBody = try binaryPlist(["streams": [["type": 96, "shk": shk, "controlPort": real]]])
            assertInvalid(session.handleSetup(setupRequest(body: controlPortBody)))
        }
    }

    func testStrictIntegerRejectsBoolAndStringForTypeDataPortControlPort() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let rejectedNonIntegers: [Any] = [true, false, "96", "5000", "0", "1", "5000.0"]

        for value in rejectedNonIntegers {
            let typeBody = try binaryPlist(["streams": [["type": value]]])
            assertInvalid(session.handleSetup(setupRequest(body: typeBody)))

            let dataPortBody = try binaryPlist(["streams": [["type": 96, "shk": shk, "dataPort": value]]])
            assertInvalid(session.handleSetup(setupRequest(body: dataPortBody)))

            let controlPortBody = try binaryPlist(["streams": [["type": 96, "shk": shk, "controlPort": value]]])
            assertInvalid(session.handleSetup(setupRequest(body: controlPortBody)))
        }
    }

    func testIntegerZeroAndOneClientPortsAreReplacedByServerPorts() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist(["streams": [["type": 96, "shk": shk, "dataPort": 0, "controlPort": 1]]])

        let result = session.handleSetup(setupRequest(body: body))

        XCTAssertEqual(result.status, 200)
        let plist = try PropertyListSerialization.propertyList(from: result.body, format: nil)
        let root = try XCTUnwrap(plist as? [String: Any])
        let streams = try XCTUnwrap(root["streams"] as? [[String: Any]])
        let stream = try XCTUnwrap(streams.first)
        XCTAssertEqual(stream["dataPort"] as? Int, 6000, "integer dataPort=0 is valid and replaced by server data port")
        XCTAssertEqual(stream["controlPort"] as? Int, 6001, "integer controlPort=1 is valid and replaced by server control port")
    }

    // MARK: - TASK-053: RECORD, PAUSE, FLUSH, TEARDOWN

    func testRecordAfterSetupAnswers200WithSessionAndEntersRecording() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        try performValidSetup(on: session)

        let result = session.handleRecord()

        XCTAssertEqual(result.status, 200)
        XCTAssertEqual(result.headers["Session"], "1")
        XCTAssertEqual(session.sessionState, .recording)
    }

    func testPauseFlushTeardownWhileRecordingAnswer200AndTransition() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        try performValidSetup(on: session)
        XCTAssertEqual(session.handleRecord().status, 200)

        let pause = session.handlePause()
        XCTAssertEqual(pause.status, 200)
        XCTAssertEqual(pause.headers["Session"], "1")
        XCTAssertEqual(session.sessionState, .paused)

        let flush = session.handleFlush()
        XCTAssertEqual(flush.status, 200)
        XCTAssertEqual(flush.headers["Session"], "1")

        let teardown = session.handleTeardown()
        XCTAssertEqual(teardown.status, 200)
        XCTAssertEqual(teardown.headers["Session"], "1")
        XCTAssertEqual(session.sessionState, .ended)
        XCTAssertNil(session.payloadKey, "TEARDOWN must clear the payload key")
    }

    func testControlMethodsWithoutSetupAnswer454WithoutSession() {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let results = [
            session.handleRecord(),
            session.handlePause(),
            session.handleFlush(),
            session.handleTeardown(),
        ]

        for result in results {
            XCTAssertEqual(result.status, 454)
            XCTAssertNil(result.headers["Session"], "454 must carry no Session header")
            XCTAssertTrue(result.headers.isEmpty)
            XCTAssertTrue(result.body.isEmpty)
        }
        XCTAssertEqual(session.sessionState, .idle)
    }

    func testRecordAfterTeardownAnswers454WithoutSession() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        try performValidSetup(on: session)
        XCTAssertEqual(session.handleRecord().status, 200)
        XCTAssertEqual(session.handleTeardown().status, 200)

        let result = session.handleRecord()

        XCTAssertEqual(result.status, 454)
        XCTAssertNil(result.headers["Session"])
    }

    func testInvalidSetupDoesNotEstablishASession() {
        let session = RTSPTransportSession { (6000, 6001, 6002) }

        _ = session.handleSetup(setupRequest(body: Data()))

        XCTAssertEqual(session.sessionState, .idle)
        XCTAssertEqual(session.handleRecord().status, 454)
    }

    private func performValidSetup(on session: RTSPTransportSession) throws {
        let body = try binaryPlist(["streams": [["type": 96, "shk": shk]]])
        XCTAssertEqual(session.handleSetup(setupRequest(body: body)).status, 200)
    }

    // MARK: - TASK-054: GET_PARAMETER, SET_PARAMETER, ANNOUNCE

    func testGetParameterDefaultsVolumeToHalfInBinaryPlist() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }

        let result = session.handleGetParameter()

        XCTAssertEqual(result.status, 200)
        XCTAssertEqual(result.headers["Session"], "1")
        XCTAssertEqual(try plistVolume(from: result.body), 0.5, accuracy: 0.0001)
    }

    func testGetParameterWithEmptyKeepaliveBodyAnswers200() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }

        let result = session.dispatch(
            method: "GET_PARAMETER",
            request: parameterRequest(method: "GET_PARAMETER")
        )

        XCTAssertEqual(result.status, 200)
        XCTAssertEqual(try plistVolume(from: result.body), 0.5, accuracy: 0.0001)
    }

    func testSetParameterStoresVolumeForLaterGetParameter() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }

        let setResult = session.handleSetParameter(try binaryPlist(["volume": 0.25]))
        XCTAssertEqual(setResult.status, 200)

        let getResult = session.handleGetParameter()
        XCTAssertEqual(getResult.status, 200)
        XCTAssertEqual(try plistVolume(from: getResult.body), 0.25, accuracy: 0.0001)
    }

    func testSetParameterAcceptsIntegerDoubleAndFloatVolumes() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let values: [(Any, Float)] = [(1, 1.0), (0.5, 0.5), (Float(0.75), 0.75)]

        for (value, expected) in values {
            XCTAssertEqual(session.handleSetParameter(try binaryPlist(["volume": value])).status, 200)
            XCTAssertEqual(try plistVolume(from: session.handleGetParameter().body), expected, accuracy: 0.0001)
        }
    }

    func testSetParameterClampsVolumeIntoZeroToOne() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }

        XCTAssertEqual(session.handleSetParameter(try binaryPlist(["volume": 2.0])).status, 200)
        XCTAssertEqual(try plistVolume(from: session.handleGetParameter().body), 1.0, accuracy: 0.0001)

        XCTAssertEqual(session.handleSetParameter(try binaryPlist(["volume": -3.0])).status, 200)
        XCTAssertEqual(try plistVolume(from: session.handleGetParameter().body), 0.0, accuracy: 0.0001)
    }

    func testSetParameterRejectsMissingOrNonNumericVolumeAndKeepsStoredValue() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        XCTAssertEqual(session.handleSetParameter(try binaryPlist(["volume": 0.25])).status, 200)

        let invalidBodies: [Data] = [
            Data(),
            Data("not a plist".utf8),
            try binaryPlist(["other": 1]),
            try binaryPlist(["volume": "loud"]),
            try binaryPlist(["volume": "0.75"]),
            try binaryPlist(["volume": true]),
            try binaryPlist([0.5, 0.5]),
        ]

        for body in invalidBodies {
            let result = session.handleSetParameter(body)
            XCTAssertEqual(result.status, 400)
            XCTAssertNil(result.headers["Session"])
            XCTAssertTrue(result.body.isEmpty)
        }
        XCTAssertEqual(try plistVolume(from: session.handleGetParameter().body), 0.25, accuracy: 0.0001)
    }

    func testAnnounceWithRawAudioSDPAnswers200() {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let sdp = """
        v=0
        o=Apple TV 1 1 IN IP4 192.168.1.10
        s=AirPlay
        c=IN IP4 0.0.0.0
        t=0 0
        m=audio 5960 RTP/AVP 96
        a=rtpmap:96 ALAC/44100/2
        """

        let result = session.handleAnnounce(Data(sdp.utf8))

        XCTAssertEqual(result.status, 200)
    }

    func testAnnounceWithoutAudioMediaLineAnswers400() {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let invalidBodies: [Data] = [
            Data(),
            Data("not sdp at all".utf8),
            Data("v=0\nm=video 6000 RTP/AVP 96\n".utf8),
            Data("v=0\nm=audio 5960 RTP/AVP 97\n".utf8),
            Data([0xFF, 0xFE, 0x00]),
        ]

        for body in invalidBodies {
            let result = session.handleAnnounce(body)
            XCTAssertEqual(result.status, 400)
            XCTAssertNil(result.headers["Session"])
            XCTAssertTrue(result.body.isEmpty)
        }
    }

    // MARK: - Helpers

    private func plistVolume(from body: Data) throws -> Float {
        var format = PropertyListSerialization.PropertyListFormat.xml
        let plist = try PropertyListSerialization.propertyList(from: body, format: &format)
        XCTAssertEqual(format, .binary, "parameter bodies must be binary plists")
        let root = try XCTUnwrap(plist as? [String: Any], "parameter body must be a dictionary")
        let number = try XCTUnwrap(root["volume"] as? NSNumber, "parameter body must carry a numeric volume")
        return number.floatValue
    }

    private func parameterRequest(method: String, body: Data = Data(), cseq: Int = 7) -> RTSPRequest {
        RTSPRequest(
            method: method,
            target: "rtsp://127.0.0.1/stream",
            headers: [
                "CSeq": String(cseq),
                "Content-Type": "application/x-apple-binary-plist",
                "Content-Length": String(body.count),
            ],
            body: body
        )
    }

    private func assertInvalid(
        _ result: RTSPTransportSession.Result,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(result.status, 400, file: file, line: line)
        XCTAssertNil(result.headers["Session"], "invalid SETUP must produce no Session header", file: file, line: line)
        XCTAssertTrue(result.headers.isEmpty, "invalid SETUP carries no headers", file: file, line: line)
        XCTAssertTrue(result.body.isEmpty, "invalid SETUP carries no body", file: file, line: line)
    }

    private func setupRequest(body: Data, cseq: Int = 1) -> RTSPRequest {
        RTSPRequest(
            method: "SETUP",
            target: "rtsp://127.0.0.1/stream",
            headers: [
                "CSeq": String(cseq),
                "Content-Type": "application/x-apple-binary-plist",
                "Content-Length": String(body.count),
            ],
            body: body
        )
    }

    private func binaryPlist(_ object: Any) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: object, format: .binary, options: 0)
    }
}
