import CryptoKit
import Foundation
import XCTest
@testable import PlayTwo

/// HAP control-channel key derivation and secure framing.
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

    // MARK: - TASK-045 — framed ChaChaPoly payloads

    func testFiveBytePlaintextSealsToLengthCiphertextTagAndOpensExactly() throws {
        let key = testKey()
        let channel = HAPSecureChannel(readKey: key, writeKey: key)
        let plaintext = Data("hello".utf8)

        XCTAssertEqual(plaintext.count, 5)

        let frame = try channel.seal(plaintext)

        XCTAssertEqual(Array(frame.prefix(2)), [0x15, 0x00])
        XCTAssertEqual(frame.count, 2 + 21)
        XCTAssertEqual(frame.dropFirst(2).count, 5 + 16)

        let opened = try channel.open(frame)
        XCTAssertEqual(opened, plaintext)
    }

    func testTwoSealsOfSamePlaintextDifferAndOpenInOrder() throws {
        let key = testKey()
        let channel = HAPSecureChannel(readKey: key, writeKey: key)
        let plaintext = Data("hello".utf8)

        let first = try channel.seal(plaintext)
        let second = try channel.seal(plaintext)

        XCTAssertNotEqual(first, second)

        let firstOpened = try channel.open(first)
        let secondOpened = try channel.open(second)
        XCTAssertEqual(firstOpened, plaintext)
        XCTAssertEqual(secondOpened, plaintext)
    }

    func testFlippedTagByteThrowsWithoutAdvancingReadCounter() throws {
        let key = testKey()
        let channel = HAPSecureChannel(readKey: key, writeKey: key)
        let plaintext = Data("hello".utf8)
        let validFrame = try channel.seal(plaintext)

        var tamperedFrame = validFrame
        let lastTagByte = tamperedFrame.index(before: tamperedFrame.endIndex)
        tamperedFrame[lastTagByte] ^= 1

        XCTAssertThrowsError(try channel.open(tamperedFrame))

        let opened = try channel.open(validFrame)
        XCTAssertEqual(opened, plaintext)
    }

    func testCounterNonceIsTwelveByteLittleEndianPerDirection() throws {
        let keyData = testKey()
        let key = SymmetricKey(data: keyData)
        let plaintext = Data("hello".utf8)
        let channel = HAPSecureChannel(readKey: keyData, writeKey: keyData)
        let incoming = HAPSecureChannel(readKey: keyData, writeKey: keyData)

        let firstOutgoing = try channel.seal(plaintext)
        let firstIncoming = try incoming.seal(plaintext)
        let openedIncomingFirst = try channel.open(firstIncoming)

        let secondOutgoing = try channel.seal(plaintext)
        let secondIncoming = try incoming.seal(plaintext)
        let openedIncomingSecond = try channel.open(secondIncoming)

        let firstNonce = [UInt8](repeating: 0, count: 12)
        var secondNonce = firstNonce
        secondNonce[0] = 1

        let expectedFirst = try independentlySealedFrame(plaintext, key: key, nonceBytes: firstNonce)
        let expectedSecond = try independentlySealedFrame(plaintext, key: key, nonceBytes: secondNonce)

        XCTAssertEqual(firstOutgoing, expectedFirst)
        XCTAssertEqual(secondOutgoing, expectedSecond)
        XCTAssertEqual(firstIncoming, expectedFirst)
        XCTAssertEqual(secondIncoming, expectedSecond)
        XCTAssertEqual(openedIncomingFirst, plaintext)
        XCTAssertEqual(openedIncomingSecond, plaintext)
    }

    // MARK: - TASK-046 — buffered streaming frames

    func testOpenFramesReturnsConcatenatedFramesFedOneByteAtATimeAndDrainsBuffer() throws {
        let key = testKey()
        let sender = HAPSecureChannel(readKey: key, writeKey: key)
        let receiver = HAPSecureChannel(readKey: key, writeKey: key)
        let firstPlaintext = Data("hello".utf8)
        let secondPlaintext = Data("world".utf8)

        let firstFrame = try sender.seal(firstPlaintext)
        let secondFrame = try sender.seal(secondPlaintext)
        var concatenated = firstFrame
        concatenated.append(secondFrame)

        var opened: [Data] = []
        for byte in concatenated {
            opened.append(contentsOf: try receiver.openFrames(Data([byte])))
        }

        XCTAssertEqual(opened, [firstPlaintext, secondPlaintext])
        XCTAssertEqual(receiveBufferByteCount(receiver), 0)
    }

    func testDeclaredBodyLengthAboveMaximumIsRejectedBeforeAllocating() throws {
        let maximumFrameLength = 1 << 20
        let lengthByteCount = 2

        XCTAssertNoThrow(try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount))

        XCTAssertThrowsError(
            try HAPSecureChannel.validateDeclaredBodyLength(maximumFrameLength - lengthByteCount + 1)
        ) { error in
            XCTAssertEqual(error as? HAPSecureChannelError, .invalidFrameLength)
        }
    }

    func testOpenFramesTamperedFrameThrowsWithoutAdvancingReadCounterAndNextValidFrameOpens() throws {
        let key = testKey()
        let sender = HAPSecureChannel(readKey: key, writeKey: key)
        let receiver = HAPSecureChannel(readKey: key, writeKey: key)
        let plaintext = Data("hello".utf8)
        let validFrame = try sender.seal(plaintext)

        var tamperedFrame = validFrame
        let lastTagByte = tamperedFrame.index(before: tamperedFrame.endIndex)
        tamperedFrame[lastTagByte] ^= 1

        XCTAssertThrowsError(try receiver.openFrames(tamperedFrame)) { error in
            XCTAssertNotEqual(error as? HAPSecureChannelError, .invalidFrameLength)
        }
        XCTAssertEqual(receiveBufferByteCount(receiver), 0)

        let opened = try receiver.openFrames(validFrame)
        XCTAssertEqual(opened, [plaintext])
    }

    func testOpenFramesReadAndWriteCountersRemainIndependentPerDirection() throws {
        let key = testKey()
        let channel = HAPSecureChannel(readKey: key, writeKey: key)
        let peer = HAPSecureChannel(readKey: key, writeKey: key)
        let plaintext = Data("hello".utf8)

        let inbound = try peer.seal(plaintext)
        XCTAssertEqual(try channel.openFrames(inbound), [plaintext])

        let outbound = try channel.seal(plaintext)
        let peerOpened = try peer.openFrames(outbound)
        XCTAssertEqual(peerOpened, [plaintext])
    }

    // MARK: - Helpers

    /// Returns the number of buffered inbound bytes, inspecting private test state.
    private func receiveBufferByteCount(_ channel: HAPSecureChannel) -> Int {
        let child = Mirror(reflecting: channel).children.first { $0.label == "receiveBuffer" }
        guard let data = child?.value as? Data else { return -1 }
        return data.count
    }

    /// Returns deterministic non-secret key bytes for tests; never logs key material.
    private func testKey() -> Data {
        Data((0..<32).map { UInt8($0) })
    }

    /// Independently constructs one expected frame with a chosen 12-byte counter nonce.
    private func independentlySealedFrame(
        _ plaintext: Data,
        key: SymmetricKey,
        nonceBytes: [UInt8]
    ) throws -> Data {
        let sealedBox = try ChaChaPoly.seal(
            plaintext,
            using: key,
            nonce: ChaChaPoly.Nonce(data: Data(nonceBytes))
        )

        var body = Data()
        body.append(contentsOf: sealedBox.ciphertext)
        body.append(contentsOf: sealedBox.tag)

        let length = body.count
        var frame = Data([UInt8(length & 0xFF), UInt8((length >> 8) & 0xFF)])
        frame.append(contentsOf: body)
        return frame
    }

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
