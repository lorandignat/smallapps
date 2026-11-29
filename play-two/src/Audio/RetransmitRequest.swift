import Foundation

/// Builds an AirPlay-2 retransmit request for one missing RTP packet.
///
/// Wire form pinned from shairport-sync `rtp_request_resend` (AirPlay-2 `0xD5`
/// path) and airplay2-rs `AIRPLAY_2_SPEC.md` §6.5: an 8-byte request, no SSRC,
/// not RTCP NACK. Byte 0 is `0x80`; byte 1 is `0xD5` (marker + PT=85); bytes
/// 2-3 are this request's own sequence number `0x0001`; bytes 4-5 are the
/// missing RTP sequence number, big-endian; bytes 6-7 are lost count `0x0001`.
/// Pure bytes only; no socket is opened here.
enum RetransmitRequest {

    static func make(missingSequence: UInt16) -> Data {
        let bytes: [UInt8] = [
            0x80,
            0xD5,
            0x00, 0x01,
            UInt8((missingSequence >> 8) & 0xFF),
            UInt8(missingSequence & 0xFF),
            0x00, 0x01,
        ]
        return Data(bytes)
    }
}
