import Foundation
import XCTest
@testable import PlayTwo

/// Jitter-buffer depth and underrun detection (TASK-034).
///
/// Delay is measured in RTP packet intervals, not wall-clock seconds: the
/// sequence number gap between consecutive reads is the deterministic fixture
/// for "inter-arrival delay". All packets are synthetic bytes built in-test and
/// parsed with `RTPPacket.parse`; no recorded traffic, no audio payloads.
final class AudioBufferTests: XCTestCase {

    private let packetInterval: UInt32 = 4096 // ALAC frames per packet (TASK-033)

    func testDelayWithinDepthDoesNotCountAsUnderrun() {
        // G3-pinned default: eight packet intervals (~740 ms at 44100 Hz).
        XCTAssertEqual(AudioBuffer.defaultDepth, 8)
        XCTAssertEqual(AudioBuffer().depth, 8)

        let buffer = AudioBuffer(depth: 4)
        let first = packet(sequence: 10, timestamp: 10 * packetInterval)
        // Four intervals later: exactly at the edge of the four-packet window.
        let delayed = packet(sequence: 14, timestamp: 14 * packetInterval)
        XCTAssertTrue(buffer.enqueue(first))
        XCTAssertFalse(buffer.enqueue(first), "duplicate sequence is not queued twice")
        XCTAssertTrue(buffer.enqueue(delayed))

        let read = [buffer.dequeue(), buffer.dequeue()]
        XCTAssertEqual(read.compactMap { $0?.sequenceNumber }, [10, 14], "released in timestamp order")
        XCTAssertEqual(read.compactMap { $0?.timestamp }, [10 * packetInterval, 14 * packetInterval])
        XCTAssertEqual(buffer.underrunCount, 0)
        XCTAssertTrue(buffer.recordedGaps.isEmpty)
    }

    func testGapBeyondDepthRecordsUnderrunAndDoesNotSkipPacket() {
        let log = EventLog()
        let buffer = AudioBuffer(depth: 4, eventLog: log)
        XCTAssertTrue(buffer.enqueue(packet(sequence: 10, timestamp: 10 * packetInterval)))
        // Ten intervals later: beyond the four-packet window, nine slots missing.
        XCTAssertTrue(buffer.enqueue(packet(sequence: 20, timestamp: 20 * packetInterval)))

        let first = buffer.dequeue()
        let afterGap = buffer.dequeue()
        XCTAssertEqual(first?.sequenceNumber, 10)
        XCTAssertEqual(afterGap?.sequenceNumber, 20, "the packet after the gap is still delivered")
        XCTAssertEqual(afterGap?.timestamp, 20 * packetInterval)
        XCTAssertEqual(buffer.underrunCount, 1)
        XCTAssertEqual(buffer.recordedGaps,
                       [AudioBuffer.SequenceGap(fromSequence: 10,
                                                toSequence: 20,
                                                missingPacketCount: 9)])
        XCTAssertTrue(log.entries.contains { $0.message.contains("underrun") },
                      "secondary: underrun is also logged when a log is supplied")
    }

    func testEmptyDequeueReturnsNilAndIncrementsUnderrun() {
        let buffer = AudioBuffer(depth: 4)

        XCTAssertNil(buffer.dequeue())
        XCTAssertEqual(buffer.underrunCount, 1)

        XCTAssertTrue(buffer.enqueue(packet(sequence: 7, timestamp: 7 * packetInterval)))
        XCTAssertEqual(buffer.dequeue()?.sequenceNumber, 7)
        XCTAssertEqual(buffer.underrunCount, 1, "a real packet is not another underrun")
        XCTAssertNil(buffer.dequeue())
        XCTAssertEqual(buffer.underrunCount, 2)
        XCTAssertTrue(buffer.recordedGaps.isEmpty, "an empty read has no sequence gap to record")
    }

    /// Minimal synthetic RTP datagram (RFC 3550 §5.1): V=2, no CSRCs,
    /// extension or padding, payload type 96, two payload bytes.
    private func packet(sequence: UInt16, timestamp: UInt32) -> RTPPacket {
        let bytes: [UInt8] = [
            0x80,
            0x60,
            UInt8(sequence >> 8), UInt8(sequence & 0xFF),
            UInt8((timestamp >> 24) & 0xFF), UInt8((timestamp >> 16) & 0xFF),
            UInt8((timestamp >> 8) & 0xFF), UInt8(timestamp & 0xFF),
            0x11, 0x22, 0x33, 0x44,
            0xAB, 0xCD,
        ]
        return RTPPacket.parse(Data(bytes))!
    }
}
