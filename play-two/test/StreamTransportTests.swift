import XCTest
@testable import PlayTwo

final class StreamTransportTests: XCTestCase {

    private func request(transport: String) -> RTSPRequest? {
        let raw = "SETUP rtsp://example/stream RTSP/1.0\r\nCSeq: 2\r\nTransport: \(transport)\r\n\r\n"
        return RTSPRequest.parse(Data(raw.utf8))
    }

    func testParsesClientControlAndTimingPorts() {
        let req = request(transport: "RTP/AVP/UDP;unicast;client_port=5000;control_port=5001;timing_port=5002")
        XCTAssertNotNil(req)
        let transport = StreamTransport.parse(from: req!)
        XCTAssertNotNil(transport)
        XCTAssertEqual(transport?.clientPort, 5000)
        XCTAssertEqual(transport?.controlPort, 5001)
        XCTAssertEqual(transport?.timingPort, 5002)
    }

    func testReturnsNilWhenControlPortMissing() {
        let req = request(transport: "RTP/AVP/UDP;unicast;client_port=5000;timing_port=5002")
        XCTAssertNotNil(req)
        XCTAssertNil(StreamTransport.parse(from: req!))
    }

    func testReturnsNilOnNonNumericPort() {
        let req = request(transport: "RTP/AVP/UDP;unicast;client_port=abc;control_port=5001;timing_port=5002")
        XCTAssertNotNil(req)
        XCTAssertNil(StreamTransport.parse(from: req!))
    }
}
