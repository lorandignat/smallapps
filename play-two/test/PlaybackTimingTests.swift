import XCTest
@testable import PlayTwo

final class PlaybackTimingTests: XCTestCase {

    func testParsesTransmitTimestamp() {
        var bytes = [UInt8](repeating: 0, count: 48)
        let ntpSeconds: UInt32 = 2_208_988_801
        bytes[40] = UInt8((ntpSeconds >> 24) & 0xFF)
        bytes[41] = UInt8((ntpSeconds >> 16) & 0xFF)
        bytes[42] = UInt8((ntpSeconds >> 8) & 0xFF)
        bytes[43] = UInt8(ntpSeconds & 0xFF)
        let data = Data(bytes)
        let packet = NTPPacket.parse(data)
        XCTAssertNotNil(packet)
        XCTAssertEqual(packet?.transmitTimestamp ?? -1, 1.0, accuracy: 0.001)
    }

    func testMapsRTPToPlaybackInstant() {
        let X: UInt32 = 1000
        let T: TimeInterval = 42.0
        let timing = NTPTiming(referenceRTP: X, referenceNTP: T, clockRate: 44100)
        let instant = timing.playbackInstant(for: X + 44100)
        XCTAssertEqual(instant, T + 1.0, accuracy: 0.001)
    }

    func testMalformedPacketReturnsNil() {
        let data = Data([UInt8](repeating: 0, count: 47))
        XCTAssertNil(NTPPacket.parse(data))
    }
}

final class NTPTimingTests: XCTestCase {

    func testParsesTransmitTimestamp() {
        var bytes = [UInt8](repeating: 0, count: 48)
        let ntpSeconds: UInt32 = 2_208_988_801
        bytes[40] = UInt8((ntpSeconds >> 24) & 0xFF)
        bytes[41] = UInt8((ntpSeconds >> 16) & 0xFF)
        bytes[42] = UInt8((ntpSeconds >> 8) & 0xFF)
        bytes[43] = UInt8(ntpSeconds & 0xFF)
        let data = Data(bytes)
        let packet = NTPPacket.parse(data)
        XCTAssertNotNil(packet)
        XCTAssertEqual(packet?.transmitTimestamp ?? -1, 1.0, accuracy: 0.001)
    }

    func testMapsRTPToPlaybackInstant() {
        let X: UInt32 = 1000
        let T: TimeInterval = 42.0
        let timing = NTPTiming(referenceRTP: X, referenceNTP: T, clockRate: 44100)
        let instant = timing.playbackInstant(for: X + 44100)
        XCTAssertEqual(instant, T + 1.0, accuracy: 0.001)
    }

    func testMalformedPacketReturnsNil() {
        let data = Data([UInt8](repeating: 0, count: 47))
        XCTAssertNil(NTPPacket.parse(data))
    }
}
