import CryptoKit
import XCTest
@testable import PlayTwo

/// Type-96 RTP payload decryption with ChaCha20-Poly1305 (TASK-056).
///
/// All packets are synthetic: the ciphertext is sealed in-test from a known
/// plaintext, key, sequence, timestamp and SSRC. No recorded traffic and no
/// real key material are used, and no key bytes are printed.
final class RTPPayloadDecryptorTests: XCTestCase {

    // MARK: - Fixtures

    private let keyBytes = Data((0..<PayloadKey.keyLength).map { UInt8($0) })
    private let plaintext = Data("ALAC-frame-bytes".utf8)

    /// Builds the 12-byte RTP fixed header with big-endian fields (RFC 3550).
    private func header(payloadType: UInt8,
                        sequence: UInt16,
                        timestamp: UInt32,
                        ssrc: UInt32) -> [UInt8] {
        [
            0x80,                                   // V=2, P=0, X=0, CC=0
            payloadType & 0x7F,                     // marker 0, payload type
            UInt8((sequence >> 8) & 0xFF), UInt8(sequence & 0xFF),
            UInt8((timestamp >> 24) & 0xFF),
            UInt8((timestamp >> 16) & 0xFF),
            UInt8((timestamp >> 8) & 0xFF),
            UInt8(timestamp & 0xFF),
            UInt8((ssrc >> 24) & 0xFF),
            UInt8((ssrc >> 16) & 0xFF),
            UInt8((ssrc >> 8) & 0xFF),
            UInt8(ssrc & 0xFF),
        ]
    }

    /// Assembles a full datagram for the given plaintext and header fields.
    private func makeDatagram(plaintext: Data,
                              sequence: UInt16,
                              timestamp: UInt32,
                              ssrc: UInt32) throws -> Data {
        let headerBytes = header(payloadType: 96,
                                 sequence: sequence,
                                 timestamp: timestamp,
                                 ssrc: ssrc)
        let nonceBytes = RTPPayloadDecryptor.nonce(forSequenceNumber: sequence)
        let nonce = try ChaChaPoly.Nonce(data: Data(nonceBytes))
        let sealed = try ChaChaPoly.seal(
            plaintext,
            using: SymmetricKey(data: keyBytes),
            nonce: nonce,
            authenticating: Data(headerBytes[4..<12])
        )
        // 8 trailing nonce bytes: the nonce's bytes 4..11, which include the
        // little-endian sequence at their offsets 0..1.
        let trailingNonce = Data(nonceBytes[4..<12])
        var datagram = Data(headerBytes)
        datagram.append(sealed.ciphertext)
        datagram.append(sealed.tag)
        datagram.append(trailingNonce)
        return datagram
    }

    private func makeDecryptor() throws -> RTPPayloadDecryptor {
        RTPPayloadDecryptor(payloadKey: try PayloadKey(bytes: keyBytes))
    }

    // MARK: - Criterion 1: known plaintext round-trips

    func testDecryptsKnownPlaintext() throws {
        let sequence: UInt16 = 0x1234
        let timestamp: UInt32 = 0x01020304
        let ssrc: UInt32 = 0x11223344
        let datagram = try makeDatagram(plaintext: plaintext,
                                        sequence: sequence,
                                        timestamp: timestamp,
                                        ssrc: ssrc)

        let decrypted = try makeDecryptor().decrypt(datagram)
        XCTAssertEqual(decrypted, plaintext)
    }

    func testDecryptsEmptyCiphertext() throws {
        let datagram = try makeDatagram(plaintext: Data(),
                                        sequence: 7,
                                        timestamp: 12345,
                                        ssrc: 0x0A0B0C0D)
        XCTAssertEqual(datagram.count,
                       RTPPayloadDecryptor.headerLength
                        + RTPPayloadDecryptor.minimumPayloadLength)
        XCTAssertEqual(try makeDecryptor().decrypt(datagram), Data())
    }

    // MARK: - Criterion 2: a flipped tag byte fails authentication

    func testFlippedTagByteThrows() throws {
        let sequence: UInt16 = 0x0102
        var datagram = try makeDatagram(plaintext: plaintext,
                                        sequence: sequence,
                                        timestamp: 999,
                                        ssrc: 0xDEADBEEF)

        // The tag is the last 16 bytes before the 8 trailing nonce bytes.
        let tagStart = datagram.count - RTPPayloadDecryptor.trailingNonceLength
            - RTPPayloadDecryptor.tagLength
        datagram[tagStart] ^= 0x01

        let decryptor = try makeDecryptor()
        XCTAssertThrowsError(try decryptor.decrypt(datagram)) { error in
            XCTAssertEqual(error as? RTPPayloadDecryptor.Error, .authenticationFailed)
        }
    }

    // MARK: - Criterion 3: unsupported payload type and truncated payload

    func testPayloadType97ThrowsUnsupported() throws {
        var datagram = Data(header(payloadType: 97,
                                   sequence: 5,
                                   timestamp: 42,
                                   ssrc: 0x01020304))
        datagram.append(Data(repeating: 0, count: RTPPayloadDecryptor.minimumPayloadLength))

        let decryptor = try makeDecryptor()
        XCTAssertThrowsError(try decryptor.decrypt(datagram)) { error in
            XCTAssertEqual(error as? RTPPayloadDecryptor.Error, .unsupportedPayloadType)
        }
    }

    func testPayloadShorterThanMinimumThrowsTruncated() throws {
        var datagram = Data(header(payloadType: 96,
                                   sequence: 5,
                                   timestamp: 42,
                                   ssrc: 0x01020304))
        // One byte short of tag + trailing nonce.
        datagram.append(Data(repeating: 0,
                             count: RTPPayloadDecryptor.minimumPayloadLength - 1))

        let decryptor = try makeDecryptor()
        XCTAssertThrowsError(try decryptor.decrypt(datagram)) { error in
            XCTAssertEqual(error as? RTPPayloadDecryptor.Error, .truncatedPayload)
        }
    }

    func testDatagramShorterThanHeaderThrowsTruncated() throws {
        let decryptor = try makeDecryptor()
        XCTAssertThrowsError(try decryptor.decrypt(Data([0x80, 0x60]))) { error in
            XCTAssertEqual(error as? RTPPayloadDecryptor.Error, .truncatedPayload)
        }
    }
}
