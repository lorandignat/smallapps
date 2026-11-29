import Network
import XCTest
@testable import PlayTwo

/// RTP parsing and the UDP receiver (TASK-031, RFC 3550 §5.1).
///
/// All fixtures are synthetic bytes built in-test; no recorded traffic, no
/// real key material, no audio payloads.
///
/// **Policy on CSRCs, extensions and padding (RFC 3550 §5.1/§5.3.1):** not
/// required for v1 audio. `RTPPacket.parse` *rejects* rather than skips:
/// a datagram with CSRC count > 0, the header-extension (X) bit set, or the
/// padding (P) bit set returns `nil`, and no padding is stripped; combined
/// with the version-2 check this means nothing is silently mis-parsed. A
/// packet is never partially parsed. The four tests below cover the required
/// cases; the rejection policy is implemented and documented in
/// `RTPPacket.parse`.
final class RTPPacketTests: XCTestCase {

    // MARK: - Criterion 1: valid 12-byte header + payload

    func testValidPacketParsesHeaderAndPayload() {
        // Synthetic RFC 3550 §5.1 datagram: V=2, P=0, X=0, CC=0; marker set;
        // payload type 96; sequence number 7; timestamp 12345; SSRC 0x11223344;
        // 4 payload bytes.
        let header: [UInt8] = [
            0x80,                 // byte 0: V=2 << 6, P=0, X=0, CC=0
            0x80 | 96,            // byte 1: M=1, payload type 96
            0x00, 0x07,           // sequence number 7 (big-endian)
            0x00, 0x00, 0x30, 0x39, // timestamp 12345 (big-endian)
            0x11, 0x22, 0x33, 0x44, // SSRC (big-endian)
        ]
        let payload: [UInt8] = [0xDE, 0xAD, 0xBE, 0xEF]

        let packet = RTPPacket.parse(Data(header + payload))

        XCTAssertNotNil(packet)
        XCTAssertEqual(packet?.sequenceNumber, 7)
        XCTAssertEqual(packet?.timestamp, 12345)
        XCTAssertEqual(packet?.payloadType, 96)
        XCTAssertEqual(packet?.marker, true)
        XCTAssertEqual(packet?.payload.count, 4)
        XCTAssertEqual(packet?.payload, Data(payload), "payload passed through unmodified")
    }

    // MARK: - Criterion 2: datagram shorter than the 12-byte header

    func testDatagramShorterThanHeaderReturnsNil() {
        // One byte short of the fixed header; nothing past byte 0 needed to
        // prove no crash and no partial parse.
        let truncated = Data([0x80, 0xE0, 0x00, 0x07, 0x00, 0x00, 0x30, 0x39, 0x11, 0x22, 0x33])
        XCTAssertEqual(truncated.count, 11)
        XCTAssertNil(RTPPacket.parse(truncated))
        XCTAssertNil(RTPPacket.parse(Data()), "empty datagram rejected, no crash")
    }

    // MARK: - Criterion 3: RTP version field is not 2

    func testNonVersion2ReturnsNil() {
        // Same synthetic packet as criterion 1 but version 1 (byte 0 = 0x40,
        // V=1, P=0, X=0, CC=0); payload byte count unchanged.
        let header: [UInt8] = [
            0x40,                 // byte 0: V=1 << 6, P=0, X=0, CC=0
            0x80 | 96,            // byte 1: M=1, payload type 96
            0x00, 0x07,
            0x00, 0x00, 0x30, 0x39,
            0x11, 0x22, 0x33, 0x44,
        ]
        let payload: [UInt8] = [0xDE, 0xAD, 0xBE, 0xEF]
        XCTAssertNil(RTPPacket.parse(Data(header + payload)))
    }

    // MARK: - Criterion 4: RTPReceiver start/stop on an ephemeral port

    func testRTPReceiverStartStopOnEphemeralPortDoesNotCrash() {
        // Ephemeral port: `.any` (port 0) lets the kernel pick a free port;
        // no fixed port is bound in tests. Binding on the simulator may fail,
        // so `.listening` *or* `.failed` is accepted; no crash either way.
        let receiver = RTPReceiver(port: .any)
        let settled = expectation(description: "receiver reports listening or failed")
        var fulfilled = false
        receiver.onStateChange = { state in
            switch state {
            case .listening, .failed:
                if !fulfilled {
                    fulfilled = true
                    settled.fulfill()
                }
            default:
                break
            }
        }

        receiver.start()
        wait(for: [settled], timeout: 5)

        switch receiver.state {
        case .listening, .failed:
            break
        default:
            XCTFail("expected .listening or .failed, got \(receiver.state)")
        }

        receiver.stop() // must complete without a crash
    }
}
