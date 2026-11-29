import XCTest
@testable import PlayTwo

/// TASK-032: pure-byte AirPlay-2 retransmit request builder.
///
/// Known-answer fixture is synthetic and pinned from shairport-sync
/// `rtp_request_resend` / airplay2-rs §6.5: `0x80 0xD5 0x00 0x01`, missing
/// sequence big-endian, `0x00 0x01`; no SSRC; no socket.
final class RetransmitRequestTests: XCTestCase {

    // MARK: - Criterion 1: missing sequence 42 -> pinned 8-byte fixture

    func testMissingSequence42MatchesPinnedEightByteFixture() {
        let output = RetransmitRequest.make(missingSequence: 42)

        let expected = Data([
            0x80,       // byte 0: V=2 plain 0x80
            0xD5,       // byte 1: marker + PT=85
            0x00, 0x01, // bytes 2-3: retransmit request's own sequence number
            0x00, 0x2A, // bytes 4-5: first lost sequence number, big-endian (42)
            0x00, 0x01, // bytes 6-7: count of lost packets, single packet
        ])

        XCTAssertEqual(output.count, 8, "AirPlay-2 retransmit request is exactly 8 bytes; no SSRC")
        XCTAssertEqual(output, expected, "known-answer fixture for missingSequence=42")
    }

    // MARK: - Criterion 2: missing sequence 0 -> non-empty, differs from 42

    func testMissingSequence0ReturnsNonEmptyRequestDifferingFromSequence42() {
        let zero = RetransmitRequest.make(missingSequence: 0)
        let sequence42 = RetransmitRequest.make(missingSequence: 42)

        XCTAssertFalse(zero.isEmpty, "sequence 0 still produces a full request")
        XCTAssertEqual(zero.count, 8, "sequence 0 request is still exactly 8 bytes")
        XCTAssertNotEqual(zero, sequence42, "missing sequence bytes must differ")
    }

    // MARK: - Criterion 3: two different missing sequences -> outputs differ

    func testTwoDifferentMissingSequencesProduceDifferentOutputs() {
        let first = RetransmitRequest.make(missingSequence: 1)
        let second = RetransmitRequest.make(missingSequence: 2)

        XCTAssertNotEqual(first, second, "different missingSequence values must produce different bytes")
    }
}
