import Foundation
import XCTest
@testable import PlayTwo

/// TASK-050 — answer binary-plist `SETUP` with `Transport`/`Session`.
///
/// Pure handler: one type-96 stream in, status + headers + binary-plist echo
/// out. No router, no sockets, no FairPlay.
final class RTSPTransportSessionTests: XCTestCase {

    // MARK: - Criterion 1: status 200, Session, Transport from injected ports

    func testType96SetupAnswers200WithSessionAndTransportFromProvider() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist([
            "streams": [
                ["type": 96, "dataPort": 5000, "controlPort": 5001]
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
        let body = try binaryPlist(["streams": [["type": 96]]])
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

    // MARK: - Criterion 2: reply body echoes type-96 stream with server ports

    func testReplyBodyEchoesType96StreamWithServerDataAndControlPorts() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist([
            "streams": [
                ["type": 96, "dataPort": 5000, "controlPort": 5001]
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
            Set(["type", "dataPort", "controlPort"]),
            "no extra fields in the echoed stream, got: \(stream.keys.sorted())"
        )
        XCTAssertEqual(Set(root.keys), Set(["streams"]), "no extra root fields, got: \(root.keys.sorted())")
    }

    func testReplyBodySuppliesServerPortsWhenClientPortsAbsent() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist(["streams": [["type": 96]]])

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
            try binaryPlist(["streams": [["type": 95], ["type": 96, "dataPort": 1, "controlPort": 2]]]),
            try binaryPlist(["streams": [["type": 96], ["type": 96]]]),
            try binaryPlist(["streams": [["type": 96], "not a dictionary"]]),
            try binaryPlist(["streams": ["not a dictionary"]]),
            try binaryPlist(["streams": ["type": 96]]),
            try binaryPlist(["type": 96]),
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
            try binaryPlist(["streams": [["type": 96, "dataPort": "5000"]]]),
            try binaryPlist(["streams": [["type": 96, "controlPort": "5001"]]]),
            try binaryPlist(["streams": [["type": 96, "dataPort": 5000.5]]]),
            try binaryPlist(["streams": [["type": 96, "controlPort": true]]]),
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

        let valid = try binaryPlist(["streams": [["type": 96]]])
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

        let type96 = try binaryPlist(["streams": [["type": 96]]])
        XCTAssertEqual(session.handleSetup(setupRequest(body: type96)).status, 200, "integer type 96 must be accepted")

        for integer in acceptedIntegers {
            let dataPortBody = try binaryPlist(["streams": [["type": 96, "dataPort": integer]]])
            XCTAssertEqual(
                session.handleSetup(setupRequest(body: dataPortBody)).status,
                200,
                "integer dataPort \(integer) must be accepted"
            )

            let controlPortBody = try binaryPlist(["streams": [["type": 96, "controlPort": integer]]])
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
            let dataPortBody = try binaryPlist(["streams": [["type": 96, "dataPort": real]]])
            assertInvalid(session.handleSetup(setupRequest(body: dataPortBody)))

            let controlPortBody = try binaryPlist(["streams": [["type": 96, "controlPort": real]]])
            assertInvalid(session.handleSetup(setupRequest(body: controlPortBody)))
        }
    }

    func testStrictIntegerRejectsBoolAndStringForTypeDataPortControlPort() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let rejectedNonIntegers: [Any] = [true, false, "96", "5000", "0", "1", "5000.0"]

        for value in rejectedNonIntegers {
            let typeBody = try binaryPlist(["streams": [["type": value]]])
            assertInvalid(session.handleSetup(setupRequest(body: typeBody)))

            let dataPortBody = try binaryPlist(["streams": [["type": 96, "dataPort": value]]])
            assertInvalid(session.handleSetup(setupRequest(body: dataPortBody)))

            let controlPortBody = try binaryPlist(["streams": [["type": 96, "controlPort": value]]])
            assertInvalid(session.handleSetup(setupRequest(body: controlPortBody)))
        }
    }

    func testIntegerZeroAndOneClientPortsAreReplacedByServerPorts() throws {
        let session = RTSPTransportSession { (6000, 6001, 6002) }
        let body = try binaryPlist(["streams": [["type": 96, "dataPort": 0, "controlPort": 1]]])

        let result = session.handleSetup(setupRequest(body: body))

        XCTAssertEqual(result.status, 200)
        let plist = try PropertyListSerialization.propertyList(from: result.body, format: nil)
        let root = try XCTUnwrap(plist as? [String: Any])
        let streams = try XCTUnwrap(root["streams"] as? [[String: Any]])
        let stream = try XCTUnwrap(streams.first)
        XCTAssertEqual(stream["dataPort"] as? Int, 6000, "integer dataPort=0 is valid and replaced by server data port")
        XCTAssertEqual(stream["controlPort"] as? Int, 6001, "integer controlPort=1 is valid and replaced by server control port")
    }

    // MARK: - Helpers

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
