import CryptoKit
import Foundation

/// Errors thrown by `HAPSecureChannel`.
enum HAPSecureChannelError: Error, Equatable {
    /// A frame is not a complete, well-formed secure frame.
    case invalidFrame

    /// A frame declares a total length above `maxFrameLength`.
    case invalidFrameLength
}

/// HAP control-channel key derivation (TASK-044) and framed encryption (TASK-045).
final class HAPSecureChannel {

    /// The two 32-byte keys for one direction each on an encrypted HAP session.
    struct ControlKeys: Equatable {
        /// Key for controller→accessory traffic (`Control-Write-Encryption-Key`).
        let writeKey: Data

        /// Key for accessory→controller traffic (`Control-Read-Encryption-Key`).
        let readKey: Data
    }

    /// HKDF salt shared by both control-channel keys.
    private static let salt = Data("Control-Salt".utf8)

    /// HKDF info for controller→accessory traffic.
    private static let writeInfo = Data("Control-Write-Encryption-Key".utf8)

    /// HKDF info for accessory→controller traffic.
    private static let readInfo = Data("Control-Read-Encryption-Key".utf8)

    /// Size in bytes of each derived control-channel key.
    private static let keyByteCount = 32

    /// Number of bytes in the little-endian counter nonce.
    private static let nonceByteCount = 12

    /// Number of bytes in the frame length field.
    private static let lengthByteCount = 2

    /// Number of bytes in the authentication tag.
    private static let tagByteCount = 16

    /// Maximum total frame length, including the length field.
    private static let maxFrameLength = 1 << 20

    /// Key for accessory→controller traffic; used to seal outbound frames.
    private let readKey: SymmetricKey

    /// Key for controller→accessory traffic; used to open inbound frames.
    private let writeKey: SymmetricKey

    /// Next read nonce counter, encoded little-endian in `nonceByteCount` bytes.
    private var readCounter = [UInt8](repeating: 0, count: HAPSecureChannel.nonceByteCount)

    /// Next write nonce counter, encoded little-endian in `nonceByteCount` bytes.
    private var writeCounter = [UInt8](repeating: 0, count: HAPSecureChannel.nonceByteCount)

    /// Bytes received but not yet consumed as complete frames.
    private var receiveBuffer = Data()

    /// Creates a per-connection channel with independent read/write directions.
    init(readKey: Data, writeKey: Data) {
        self.readKey = SymmetricKey(data: readKey)
        self.writeKey = SymmetricKey(data: writeKey)
    }

    /// Creates a channel from the HAP control keys.
    convenience init(controlKeys: ControlKeys) {
        self.init(readKey: controlKeys.readKey, writeKey: controlKeys.writeKey)
    }

    /// Seals one plaintext payload as `[2-byte LE length][ciphertext][16-byte tag]`.
    ///
    /// ChaCha20-Poly1305 uses no AAD and the current 12-byte little-endian
    /// write counter. The counter advances only after a successful seal.
    func seal(_ plaintext: Data) throws -> Data {
        let nonce = try ChaChaPoly.Nonce(data: Data(writeCounter))
        let sealedBox = try ChaChaPoly.seal(plaintext, using: readKey, nonce: nonce)
        let bodyLength = sealedBox.ciphertext.count + sealedBox.tag.count

        guard bodyLength <= Int(UInt16.max) else { throw HAPSecureChannelError.invalidFrame }

        var frame = Data(capacity: Self.lengthByteCount + bodyLength)
        frame.append(UInt8(bodyLength & 0xFF))
        frame.append(UInt8((bodyLength >> 8) & 0xFF))
        frame.append(contentsOf: sealedBox.ciphertext)
        frame.append(contentsOf: sealedBox.tag)

        incrementLittleEndianCounter(&writeCounter)
        return frame
    }

    /// Opens one complete `[2-byte LE length][ciphertext][16-byte tag]` frame.
    ///
    /// ChaCha20-Poly1305 uses no AAD and the current 12-byte little-endian
    /// read counter. The counter advances only after successful authentication.
    func open(_ frame: Data) throws -> Data {
        let bytes = [UInt8](frame)

        guard bytes.count >= Self.lengthByteCount else { throw HAPSecureChannelError.invalidFrame }

        let bodyLength = Int(bytes[0]) | (Int(bytes[1]) << 8)

        guard bodyLength >= Self.tagByteCount,
              bytes.count == Self.lengthByteCount + bodyLength
        else { throw HAPSecureChannelError.invalidFrame }

        let ciphertextEnd = bytes.count - Self.tagByteCount
        let nonce = try ChaChaPoly.Nonce(data: Data(readCounter))
        let sealedBox = try ChaChaPoly.SealedBox(
            nonce: nonce,
            ciphertext: Data(bytes[Self.lengthByteCount..<ciphertextEnd]),
            tag: Data(bytes[ciphertextEnd...])
        )
        let plaintext = try ChaChaPoly.open(sealedBox, using: writeKey)

        incrementLittleEndianCounter(&readCounter)
        return plaintext
    }

    /// Opens every complete frame in `data`, retaining an incomplete suffix.
    ///
    /// Complete frames are removed from the receive buffer before opening.
    /// Authentication failure does not advance the read counter.
    func openFrames(_ data: Data) throws -> [Data] {
        receiveBuffer.append(contentsOf: data)

        var plaintexts: [Data] = []

        while receiveBuffer.count >= Self.lengthByteCount {
            let declaredBodyLength =
                Int(receiveBuffer[receiveBuffer.startIndex]) |
                (Int(receiveBuffer[receiveBuffer.index(after: receiveBuffer.startIndex)]) << 8)
            let totalLength = declaredBodyLength + Self.lengthByteCount

            try Self.validateDeclaredBodyLength(declaredBodyLength)

            guard receiveBuffer.count >= totalLength else { break }

            let startIndex = receiveBuffer.startIndex
            let endIndex = receiveBuffer.index(startIndex, offsetBy: totalLength)
            let frame = Data(receiveBuffer[startIndex..<endIndex])
            receiveBuffer.removeSubrange(startIndex..<endIndex)

            let plaintext = try open(frame)
            plaintexts.append(plaintext)
        }

        return plaintexts
    }

    /// Rejects a declared body length whose complete frame exceeds `maxFrameLength`.
    static func validateDeclaredBodyLength(_ declaredBodyLength: Int) throws {
        if declaredBodyLength + Self.lengthByteCount > Self.maxFrameLength {
            throw HAPSecureChannelError.invalidFrameLength
        }
    }

    /// Increments a little-endian counter byte array in place, wrapping at its full width.
    private func incrementLittleEndianCounter(_ counter: inout [UInt8]) {
        for index in counter.indices {
            if counter[index] == UInt8.max {
                counter[index] = 0
            } else {
                counter[index] += 1
                return
            }
        }
    }

    /// Derives the HAP write/read keys from the pair-verify X25519 shared
    /// secret using HKDF-SHA512, salt `Control-Salt`, the HAP directional info
    /// strings, and 32-byte outputs.
    static func deriveControlKeys(sharedSecret: Data) -> ControlKeys {
        let inputKeyMaterial = SymmetricKey(data: sharedSecret)
        let writeKey = HKDF<SHA512>.deriveKey(
            inputKeyMaterial: inputKeyMaterial,
            salt: salt,
            info: writeInfo,
            outputByteCount: keyByteCount
        )
        let readKey = HKDF<SHA512>.deriveKey(
            inputKeyMaterial: inputKeyMaterial,
            salt: salt,
            info: readInfo,
            outputByteCount: keyByteCount
        )
        return ControlKeys(
            writeKey: symmetricKeyData(writeKey),
            readKey: symmetricKeyData(readKey)
        )
    }

    /// Copies CryptoKit key bytes into `Data` without exposing or logging them.
    private static func symmetricKeyData(_ key: SymmetricKey) -> Data {
        key.withUnsafeBytes { Data($0) }
    }
}
