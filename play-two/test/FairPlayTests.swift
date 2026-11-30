import XCTest
@testable import PlayTwo

final class FairPlayTests: XCTestCase {
    func testSetupUsesCImplementation() throws {
        let session = try FairPlay.Session()
        var request = Data(count: 16)
        request[4] = 0x03
        request[14] = 0x00

        let response = try session.setup(request: request)

        XCTAssertEqual(response.count, 142)
        XCTAssertEqual(Array(response.prefix(14)), [
            0x46, 0x50, 0x4c, 0x59, 0x03, 0x01, 0x02, 0x00,
            0x00, 0x00, 0x00, 0x82, 0x02, 0x00
        ])
    }

    func testSetupRejectsInvalidRequestBeforeCFunctionCall() throws {
        let session = try FairPlay.Session()
        XCTAssertThrowsError(try session.setup(request: Data(count: 15))) { error in
            XCTAssertEqual(error as? FairPlay.Error, .invalidRequestLength(expected: 16, actual: 15))
        }

        var unsupportedVersion = Data(count: 16)
        unsupportedVersion[4] = 0x02
        XCTAssertThrowsError(try session.setup(request: unsupportedVersion)) { error in
            XCTAssertEqual(error as? FairPlay.Error, .unsupportedVersion)
        }
    }

    func testSetupRejectsOutOfRangeModeBeforeCFunctionCall() throws {
        let session = try FairPlay.Session()
        var request = Data(count: 16)
        request[4] = 0x03
        request[14] = 0x04

        XCTAssertThrowsError(try session.setup(request: request)) { error in
            XCTAssertEqual(error as? FairPlay.Error, .invalidSetupMode)
        }
    }

    func testHandshakeUsesCImplementationAndEchoesRequestTail() throws {
        let session = try FairPlay.Session()
        var setup = Data(count: 16)
        setup[4] = 0x03
        setup[14] = 0x00
        _ = try session.setup(request: setup)

        var request = Data(count: 164)
        request[4] = 0x03
        for index in 144..<164 {
            request[index] = UInt8(index - 144)
        }

        let response = try session.handshake(request: request)

        XCTAssertEqual(response.count, 32)
        XCTAssertEqual(Array(response.prefix(12)), [
            0x46, 0x50, 0x4c, 0x59, 0x03, 0x01, 0x04, 0x00,
            0x00, 0x00, 0x00, 0x14
        ])
        XCTAssertEqual(response.suffix(20), request.suffix(20))
    }

    func testHandshakeRequiresSetup() throws {
        let session = try FairPlay.Session()
        var request = Data(count: 164)
        request[4] = 0x03

        XCTAssertThrowsError(try session.handshake(request: request)) { error in
            XCTAssertEqual(error as? FairPlay.Error, .setupRequired)
        }
    }

    func testDecryptRequiresHandshakeAndUsesCImplementation() throws {
        let session = try FairPlay.Session()
        XCTAssertThrowsError(try session.decrypt(input: Data(count: 72))) { error in
            XCTAssertEqual(error as? FairPlay.Error, .handshakeRequired)
        }

        var setup = Data(count: 16)
        setup[4] = 0x03
        setup[14] = 0x00
        _ = try session.setup(request: setup)

        XCTAssertThrowsError(try session.decrypt(input: Data(count: 72))) { error in
            XCTAssertEqual(error as? FairPlay.Error, .handshakeRequired)
        }

        var handshake = Data(count: 164)
        handshake[4] = 0x03
        _ = try session.handshake(request: handshake)

        let output = try session.decrypt(input: Data(count: 72))
        XCTAssertEqual(output.count, 16)
    }

    func testPlaceholderAudioReturnsSyntheticWavTone() {
        let bytes = FairPlay.placeholderAudio(for: Data([0xAA, 0xBB, 0xCC]))
        XCTAssertFalse(bytes.isEmpty)
        XCTAssertEqual(String(data: bytes.prefix(4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: bytes[8..<12], encoding: .ascii), "WAVE")
        XCTAssertGreaterThan(bytes.count, 44)
    }
}
