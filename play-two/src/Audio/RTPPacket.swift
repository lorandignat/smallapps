import Foundation

/// One RTP audio packet parsed from a single UDP datagram (RFC 3550 §5.1).
///
/// TASK-031: pure parsing, no decryption and no jitter handling — ``payload``
/// is passed through as received `Data`. The fixed header is 12 bytes:
/// version (2 bits), padding (P), extension (X), CSRC count (CC), marker (M),
/// payload type (PT), sequence number, timestamp, SSRC. Field layout follows
/// RFC 3550; nothing is invented.
///
/// **v1 audio policy:** a datagram is rejected (`parse` returns `nil`) unless
/// its version is 2 and CSRC count is 0, the extension bit is clear and the
/// padding bit is clear. CSRC lists, header extensions (RFC 3550 §5.3.1) and
/// padding (RFC 3550 §5.1, padding removal) are not required for v1 audio;
/// rejecting them explicitly is preferred over silently mis-parsing. A
/// datagram shorter than the 12-byte header is rejected; an empty payload is
/// accepted. The payload is not validated.
struct RTPPacket: Equatable {

    /// Bytes in the RTP fixed header. (RFC 3550 §5.1)
    static let headerLength = 12

    /// The only RTP version `parse` accepts. (RFC 3550 §5.1)
    static let rtpVersion: UInt8 = 2

    /// Marker bit set by the sender; per-packet meaning depends on the payload
    /// format (for audio it often marks the start of a talkspurt). Unused
    /// here. (RFC 3550 §5.1)
    let marker: Bool

    /// Payload type (7 bits); which codec the payload carries. Not validated;
    /// AirPlay audio uses 96 in practice. (RFC 3550 §5.1)
    let payloadType: UInt8

    /// Sequence number, increments per packet, wraps modulo 2^16. Used for
    /// retransmit gap detection downstream. (RFC 3550 §5.1)
    let sequenceNumber: UInt16

    /// Sampling instant of the first octet in `payload`, in sender clock
    /// units. (RFC 3550 §5.1)
    let timestamp: UInt32

    /// Synchronization source identifier of the sender. (RFC 3550 §5.1)
    let ssrc: UInt32

    /// Payload bytes after the header; passed through unmodified, no
    /// decryption (out of scope, see TASK-031 notes).
    let payload: Data

    /// Parses one UDP datagram into an `RTPPacket`.
    ///
    /// Returns `nil`, with no crash, when `data` is shorter than
    /// ``headerLength`` bytes, when the RTP version field is not 2, or when
    /// CSRC count > 0, the header-extension bit is set, or the padding bit is
    /// set (see the v1 audio policy above). Big-endian network byte order,
    /// per RFC 3550 §5.1. `data` may be any `Data`, including a slice.
    static func parse(_ data: Data) -> RTPPacket? {
        let bytes = [UInt8](data)
        guard bytes.count >= headerLength else { return nil }

        let version = (bytes[0] >> 6) & 0x03
        guard version == rtpVersion else { return nil }

        // P bit: padding octets at the end; X bit: header extension; CC: CSRC
        // list. Not supported in v1; reject rather than silently mis-parse.
        let hasPadding = (bytes[0] & 0x20) != 0
        let hasExtension = (bytes[0] & 0x10) != 0
        let csrcCount = bytes[0] & 0x0F
        guard !hasPadding, !hasExtension, csrcCount == 0 else { return nil }

        let marker = (bytes[1] & 0x80) != 0
        let payloadType = bytes[1] & 0x7F
        let sequenceNumber = (UInt16(bytes[2]) << 8) | UInt16(bytes[3])
        let timestamp = readUInt32(bytes, offset: 4)
        let ssrc = readUInt32(bytes, offset: 8)
        let payload = Data(bytes[headerLength...])

        return RTPPacket(marker: marker,
                         payloadType: payloadType,
                         sequenceNumber: sequenceNumber,
                         timestamp: timestamp,
                         ssrc: ssrc,
                         payload: payload)
    }

    /// Reads a big-endian UInt32. (RFC 3550 §5.1 network byte order)
    private static func readUInt32(_ bytes: [UInt8], offset: Int) -> UInt32 {
        (UInt32(bytes[offset]) << 24)
            | (UInt32(bytes[offset + 1]) << 16)
            | (UInt32(bytes[offset + 2]) << 8)
            | UInt32(bytes[offset + 3])
    }
}
