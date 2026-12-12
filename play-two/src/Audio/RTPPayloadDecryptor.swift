import CryptoKit
import Foundation

/// Decrypts AirPlay 2 realtime (type-96) RTP datagrams (TASK-056).
///
/// On-wire layout from SPIKE-003, applied to the bytes after the 12-byte RTP
/// header:
///
///     [ciphertext][16-byte Poly1305 tag][8 trailing nonce bytes]
///
/// The ChaCha20-Poly1305 nonce is 12 zero bytes except bytes 4..5, which carry
/// the RTP sequence number in **native (little-endian)** order. The additional
/// authenticated data is RTP header bytes 4..11 (timestamp and SSRC, big-endian
/// as they appear on the wire). The trailing 8 bytes are part of the datagram
/// layout but are not used to build the nonce here; they only count toward the
/// minimum payload length.
///
/// The key bytes are never logged. No FairPlay material is involved: the key is
/// the 32-byte stream payload key carried in ``PayloadKey``.
struct RTPPayloadDecryptor {

    /// Errors raised while decrypting one datagram.
    enum Error: Swift.Error, Equatable {
        /// The RTP payload type was not 96.
        case unsupportedPayloadType

        /// The datagram had fewer than the tag plus trailing-nonce bytes after
        /// the RTP header.
        case truncatedPayload

        /// The RTP header could not be parsed (wrong version, CSRCs, padding or
        /// a header extension).
        case malformedHeader

        /// The Poly1305 tag did not authenticate the ciphertext.
        case authenticationFailed
    }

    /// The only RTP payload type this decryptor accepts.
    static let supportedPayloadType: UInt8 = 96

    /// Bytes in the RTP fixed header. (RFC 3550 §5.1)
    static let headerLength = 12

    /// Bytes in the Poly1305 authentication tag.
    static let tagLength = 16

    /// Bytes in the trailing nonce field carried after the tag.
    static let trailingNonceLength = 8

    /// Bytes in the ChaCha20-Poly1305 nonce.
    static let nonceLength = 12

    /// Minimum bytes after the RTP header: tag plus trailing nonce, with an
    /// empty ciphertext.
    static let minimumPayloadLength = tagLength + trailingNonceLength

    /// The ChaCha20-Poly1305 key derived from the 32-byte payload key.
    private let key: SymmetricKey

    /// Creates a decryptor for one stream's payload key.
    init(payloadKey: PayloadKey) {
        self.key = SymmetricKey(data: payloadKey.bytes)
    }

    /// Decrypts one type-96 RTP datagram and returns the plaintext payload.
    ///
    /// - Parameter datagram: A complete UDP datagram: 12-byte RTP header,
    ///   ciphertext, 16-byte tag and 8 trailing nonce bytes.
    /// - Returns: The decrypted ciphertext bytes (ALAC frame).
    /// - Throws: ``Error/unsupportedPayloadType``, ``Error/truncatedPayload``,
    ///   ``Error/malformedHeader`` or ``Error/authenticationFailed``.
    func decrypt(_ datagram: Data) throws -> Data {
        let bytes = [UInt8](datagram)

        guard bytes.count >= Self.headerLength else { throw Error.truncatedPayload }

        let payloadType = bytes[1] & 0x7F
        guard payloadType == Self.supportedPayloadType else {
            throw Error.unsupportedPayloadType
        }

        let payloadLength = bytes.count - Self.headerLength
        guard payloadLength >= Self.minimumPayloadLength else {
            throw Error.truncatedPayload
        }

        // Reuse the shared parser for header validation (version, CSRC,
        // padding, extension) so this type agrees with the rest of the audio
        // pipeline on what a valid RTP header is.
        guard let packet = RTPPacket.parse(datagram) else {
            throw Error.malformedHeader
        }

        let payloadStart = Self.headerLength
        let tagStart = bytes.count - Self.trailingNonceLength - Self.tagLength
        let ciphertext = Data(bytes[payloadStart..<tagStart])
        let tag = Data(bytes[tagStart..<(tagStart + Self.tagLength)])

        let nonceBytes = Self.nonce(forSequenceNumber: packet.sequenceNumber)
        let aad = Data(bytes[4..<12])

        do {
            let nonce = try ChaChaPoly.Nonce(data: Data(nonceBytes))
            let sealedBox = try ChaChaPoly.SealedBox(
                nonce: nonce,
                ciphertext: ciphertext,
                tag: tag
            )
            return try ChaChaPoly.open(sealedBox, using: key, authenticating: aad)
        } catch {
            throw Error.authenticationFailed
        }
    }

    /// Builds the 12-byte ChaCha20-Poly1305 nonce: zeros except bytes 4..5,
    /// which carry the RTP sequence number in native little-endian order.
    static func nonce(forSequenceNumber sequenceNumber: UInt16) -> [UInt8] {
        var nonce = [UInt8](repeating: 0, count: nonceLength)
        nonce[4] = UInt8(sequenceNumber & 0xFF)
        nonce[5] = UInt8((sequenceNumber >> 8) & 0xFF)
        return nonce
    }
}
