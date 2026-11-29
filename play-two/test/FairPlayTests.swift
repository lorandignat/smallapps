import XCTest
@testable import PlayTwo

/// TASK-027: FairPlay v3 boundary stub tests (DEC-016).
///
/// These tests verify the honest injection boundary only. They are NOT Apple
/// FairPlay v3, NOT real DRM crypto, NOT interop evidence, and they contain no
/// real Apple DRM/key-table material. All fixtures are synthetic bytes created
/// in-test. The implementation intentionally throws `.notImplemented` for valid
/// inputs until the human supplies a real FairPlay v3 implementation out-of-band.
final class FairPlayTests: XCTestCase {

    private let validChallenge = Data((0..<16).map { UInt8($0) })
    private let syntheticKeyTable = Data([0x01, 0x02, 0x03, 0x04])

    func testValidChallengeAndNonEmptyKeyTableThrowsNotImplemented() {
        XCTAssertThrowsError(
            try FairPlay.generateAppleResponse(challenge: validChallenge, keyTable: syntheticKeyTable)
        ) { error in
            XCTAssertEqual(error as? FairPlay.Error, .notImplemented)
        }
    }

    func testWrongChallengeLengthThrowsInvalidChallengeLength() {
        let shortChallenge = Data([0x00, 0x01, 0x02, 0x03])

        XCTAssertThrowsError(
            try FairPlay.generateAppleResponse(challenge: shortChallenge, keyTable: syntheticKeyTable)
        ) { error in
            XCTAssertEqual(
                error as? FairPlay.Error,
                .invalidChallengeLength(expected: FairPlay.challengeLength, actual: shortChallenge.count)
            )
        }
    }

    func testMissingKeyTableThrowsMissingKeyTable() {
        let emptyKeyTable = Data()

        XCTAssertThrowsError(
            try FairPlay.generateAppleResponse(challenge: validChallenge, keyTable: emptyKeyTable)
        ) { error in
            XCTAssertEqual(error as? FairPlay.Error, .missingKeyTable)
        }
    }

    // DEC-020: demo placeholder audio (NOT FairPlay v3, NOT decryption).
    func testPlaceholderAudioReturnsSyntheticWavTone() {
        let bytes = FairPlay.placeholderAudio(for: Data([0xAA, 0xBB, 0xCC]))
        XCTAssertFalse(bytes.isEmpty)
        // Minimal WAV header check: "RIFF" .... "WAVE"
        XCTAssertEqual(String(data: bytes.prefix(4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: bytes[8..<12], encoding: .ascii), "WAVE")
        XCTAssertGreaterThan(bytes.count, 44)
    }

    // DEC-016: FairPlay v3 boundary stub — stream-key decryption (NOT Apple FairPlay
    // v3, NOT real DRM crypto, NOT interop). Synthetic bytes only; the
    // implementation intentionally throws `.notImplemented` for valid inputs until
    // the human supplies a real FairPlay v3 implementation out-of-band.
    func testDecryptStreamKeyValidInputsThrowsNotImplemented() {
        let encryptedKey = Data([0xAA, 0xBB, 0xCC, 0xDD])
        let keyTable = Data([0x01, 0x02, 0x03, 0x04])

        XCTAssertThrowsError(
            try FairPlay.decryptStreamKey(encryptedKey: encryptedKey, keyTable: keyTable)
        ) { error in
            XCTAssertEqual(error as? FairPlay.Error, .notImplemented)
        }
    }

    func testDecryptStreamKeyEmptyEncryptedKeyThrowsEmptyEncryptedKey() {
        let emptyEncryptedKey = Data()
        let keyTable = Data([0x01, 0x02, 0x03, 0x04])

        XCTAssertThrowsError(
            try FairPlay.decryptStreamKey(encryptedKey: emptyEncryptedKey, keyTable: keyTable)
        ) { error in
            XCTAssertEqual(error as? FairPlay.Error, .emptyEncryptedKey)
        }
    }

    func testDecryptStreamKeyMissingKeyTableThrowsMissingKeyTable() {
        let encryptedKey = Data([0xAA, 0xBB, 0xCC, 0xDD])
        let emptyKeyTable = Data()

        XCTAssertThrowsError(
            try FairPlay.decryptStreamKey(encryptedKey: encryptedKey, keyTable: emptyKeyTable)
        ) { error in
            XCTAssertEqual(error as? FairPlay.Error, .missingKeyTable)
        }
    }
}
