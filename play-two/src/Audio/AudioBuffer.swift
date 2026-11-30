import Foundation

/// A bounded jitter buffer for decrypted RTP audio packets (TASK-034).
///
/// `depth` is a count of RTP packet intervals. An arrival whose sequence number
/// is no more than `depth` ahead of the last packet handed to the consumer is
/// within the jitter window: it is queued and released in timestamp order with
/// no underrun. A larger forward jump means the consumer would have drained the
/// buffer before that packet arrived, so one underrun is counted and the jump is
/// kept in ``recordedGaps``; the packet is still returned rather than being
/// silently skipped. Sequence numbers in the upper half of the 16-bit space
/// relative to the last read are late retransmissions, not forward gaps.
///
/// Packets are held as `RTPPacket` values keyed by sequence number. No PCM is
/// stored here: decoding belongs to TASK-033. Reads and writes may come from
/// different queues, so all state is guarded by one lock.
final class AudioBuffer {

    /// A forward sequence jump that was reported as an underrun.
    struct SequenceGap: Equatable {
        /// Sequence number of the last packet the consumer received.
        let fromSequence: UInt16

        /// Sequence number of the first packet after the gap.
        let toSequence: UInt16

        /// RTP sequence slots between the two, excluding both endpoints.
        let missingPacketCount: Int
    }

    /// Eight packets: roughly 740 ms at 44100 Hz with 4096-frame ALAC packets,
    /// enough to absorb normal Wi-Fi jitter without a long start-up delay.
    /// Pinned by `AudioBufferTests`.
    static let defaultDepth = 8

    /// Keep the diagnostic history bounded across a long listen.
    private static let gapHistoryLimit = 100

    /// Maximum number of packets held and the jitter window in packet intervals.
    let depth: Int

    /// Optional diagnostic sink; the underrun count never depends on it.
    private let eventLog: EventLog?

    private let lock = NSLock()
    private var packets: [UInt16: RTPPacket] = [:]
    private var anchorTimestamp: UInt32?
    private var lastDequeuedSequence: UInt16?
    private var underruns = 0
    private var gaps: [SequenceGap] = []

    /// - Parameters:
    ///   - depth: Jitter window and capacity, in RTP packets. Must be positive.
    ///   - eventLog: When supplied, each underrun and overflow adds one line.
    init(depth: Int = AudioBuffer.defaultDepth, eventLog: EventLog? = nil) {
        precondition(depth > 0, "AudioBuffer depth must be at least one packet")
        self.depth = depth
        self.eventLog = eventLog
    }

    /// Number of underruns observed so far, including reads from an empty buffer.
    var underrunCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return underruns
    }

    /// Forward sequence gaps that produced an underrun, in the order seen.
    var recordedGaps: [SequenceGap] {
        lock.lock()
        defer { lock.unlock() }
        return gaps
    }

    /// Packets currently waiting to be read.
    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return packets.count
    }

    /// Adds one packet to the buffer.
    ///
    /// Returns `false` when a copy of that sequence number is already buffered
    /// or when the buffer is full. A rejected packet is dropped deliberately:
    /// this is a bounded buffer, and the diagnostic log records the overflow.
    @discardableResult
    func enqueue(_ packet: RTPPacket) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        if anchorTimestamp == nil { anchorTimestamp = packet.timestamp }
        guard packets[packet.sequenceNumber] == nil else { return false }
        guard packets.count < depth else {
            eventLog?.record("AudioBuffer overflow: dropped sequence \(packet.sequenceNumber)")
            return false
        }
        packets[packet.sequenceNumber] = packet
        return true
    }

    /// Returns the waiting packet with the earliest timestamp, or `nil` when
    /// the buffer is empty. An empty read increments ``underrunCount``.
    func dequeue() -> RTPPacket? {
        lock.lock()
        defer { lock.unlock() }

        guard let packet = packets.values.min(by: { precedes($0, $1) }) else {
            noteUnderrunLocked("empty buffer")
            return nil
        }

        if let previous = lastDequeuedSequence {
            let distance = forwardDistance(from: previous, to: packet.sequenceNumber)
            if distance > depth && distance <= Int(UInt16.max / 2) {
                let gap = SequenceGap(fromSequence: previous,
                                      toSequence: packet.sequenceNumber,
                                      missingPacketCount: distance - 1)
                gaps.append(gap)
                if gaps.count > AudioBuffer.gapHistoryLimit {
                    gaps.removeFirst(gaps.count - AudioBuffer.gapHistoryLimit)
                }
                noteUnderrunLocked("sequence gap \(previous) -> \(packet.sequenceNumber) "
                    + "(\(gap.missingPacketCount) missing packets)")
            }
        }

        packets.removeValue(forKey: packet.sequenceNumber)
        lastDequeuedSequence = packet.sequenceNumber
        return packet
    }

    /// Timestamp order relative to the first arrival, so a UInt32 wrap does not
    /// put fresh packets behind old ones. Equal timestamps break by sequence.
    private func precedes(_ lhs: RTPPacket, _ rhs: RTPPacket) -> Bool {
        let anchor = anchorTimestamp ?? lhs.timestamp
        let left = Int64(Int32(bitPattern: lhs.timestamp &- anchor))
        let right = Int64(Int32(bitPattern: rhs.timestamp &- anchor))
        if left != right { return left < right }
        return lhs.sequenceNumber < rhs.sequenceNumber
    }

    /// Forward distance on the wrapping 16-bit RTP sequence space.
    private func forwardDistance(from: UInt16, to: UInt16) -> Int {
        let delta = Int(to) - Int(from)
        return delta >= 0 ? delta : delta + Int(UInt16.max) + 1
    }

    private func noteUnderrunLocked(_ detail: String) {
        underruns += 1
        eventLog?.record("AudioBuffer underrun: \(detail)")
    }
}
