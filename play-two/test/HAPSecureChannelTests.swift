import Foundation
import XCTest
@testable import PlayTwo

/// HAP control-channel key derivation (TASK-044).
final class HAPSecureChannelTests: XCTestCase {

    // MARK: - Criterion 1 — HAP HKDF-SHA512 write/read keys

    func testDerivesWriteAndReadKeysUsingHAPHKDFParameters() {
        let sharedSecret = hexData("4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742")
        let keys = HAPSecureChannel.deriveControlKeys(sharedSecret: sharedSecret)

        XCTAssertEqual(
            keys.writeKey,
            hexData("55af022545eaa2dc8d998d047e055ec37025a759d96aef78d1523a832844b011")
        )
        XCTAssertEqual(
            keys.readKey,
            hexData("522fa526a28d246e23ad85295ab1be5f06d279cf67da2e1263e34dab427fe463")
        )
    }

    // MARK: - Criterion 2 — different shared secret, different keys

    func testDifferentSharedSecretDerivesDifferentKeys() {
        let original = HAPSecureChannel.deriveControlKeys(
            sharedSecret: hexData("4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742")
        )
        let different = HAPSecureChannel.deriveControlKeys(
            sharedSecret: hexData("4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161743")
        )

        XCTAssertFalse(different.writeKey == original.writeKey, "a different secret changes writeKey")
        XCTAssertFalse(different.readKey == original.readKey, "a different secret changes readKey")
    }

    // MARK: - Helpers

    /// Decodes a lowercase hex string into bytes.
    private func hexData(_ hex: String) -> Data {
        var data = Data(capacity: hex.count / 2)
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            data.append(UInt8(hex[index..<next], radix: 16)!)
            index = next
        }
        return data
    }
}
