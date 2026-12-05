import Foundation
import XCTest
@testable import PlayTwo

/// The FairPlay stream-key boundary (TASK-036).
///
/// The first test drives the real `PlayFairSession` with synthetic 16-, 164-
/// and 72-byte request bytes: the key is the session's 16-byte decrypt output
/// verbatim. No DRM material, no network and no audio playback is involved;
/// the assertions compare byte counts and bytes only.
final class StreamKeyTests: XCTestCase {

    func testRealSessionDecryptOutputIsWrappedUnchanged() throws {
        let session = try FairPlay.Session()

        var setup = Data(count: 16)
        setup[4] = 0x03
        setup[14] = 0x00
        _ = try session.setup(request: setup)

        var handshake = Data(count: 164)
        handshake[4] = 0x03
        _ = try session.handshake(request: handshake)

        let decrypted = try session.decrypt(input: Data(count: 72))
        XCTAssertEqual(decrypted.count, 16, "the real session returns one key block")

        let key = try StreamKey(bytes: decrypted)

        XCTAssertEqual(key.bytes.count, 16)
        XCTAssertEqual(key.bytes, decrypted, "the key is the decrypt output verbatim")
    }

    func testInvalidLengthsAreRejectedAndRetainNoKey() {
        for length in [0, 15, 17] {
            var key: StreamKey?
            do {
                key = try StreamKey(bytes: Data(count: length))
                XCTFail("\(length) bytes must not produce a key")
            } catch {
                XCTAssertNil(key, "a rejected length stores no key bytes")
                XCTAssertEqual(error as? StreamKey.Error,
                               .invalidLength(expected: 16, actual: length),
                               "\(length) bytes must report the expected and actual length")
            }
        }
    }

    func testKeyIsAnOpaqueCarrierAndAudioBytesAreNotAccepted() throws {
        let material = Data((0..<16).map { UInt8($0) })
        let key = try StreamKey(bytes: material)

        XCTAssertEqual(StreamKey.keyLength, 16)
        XCTAssertEqual(key.bytes, material, "16 bytes are carried verbatim, in order")

        // A sound blob (WAV-like, longer than 16 bytes) is audio, not a key;
        // it must never become key material in this path.
        var wavLike = Data("RIFF".utf8)
        wavLike.append(Data(count: 40))
        XCTAssertThrowsError(try StreamKey(bytes: wavLike)) { error in
            XCTAssertEqual(error as? StreamKey.Error,
                           .invalidLength(expected: 16, actual: wavLike.count))
        }
    }
}
