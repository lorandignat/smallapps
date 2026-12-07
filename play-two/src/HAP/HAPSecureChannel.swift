import CryptoKit
import Foundation

/// HAP control-channel key derivation (TASK-044).
enum HAPSecureChannel {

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
