import Foundation
import XCTest
@testable import PlayTwo

/// TASK-052 — validated, immutable 32-byte payload key material.
final class PayloadKeyTests: XCTestCase {

    func testStoresExactly32BytesUnchanged() throws {
        let bytes = Data((0..<32).map { UInt8($0) })

        let key = try PayloadKey(bytes: bytes)

        XCTAssertTrue(key.bytes == bytes, "key bytes must be preserved unchanged")
        XCTAssertEqual(key.bytes.count, 32)
    }

    func testAcceptsArbitraryByteValuesWithoutTransformation() throws {
        let bytes = Data([
            0x00, 0xFF, 0x10, 0x20, 0x30, 0x40, 0x50, 0x60,
            0x70, 0x80, 0x90, 0xA0, 0xB0, 0xC0, 0xD0, 0xE0,
            0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08,
            0xF0, 0xF1, 0xF2, 0xF3, 0xF4, 0xF5, 0xF6, 0xF7,
        ])

        let key = try PayloadKey(bytes: bytes)

        XCTAssertTrue(key.bytes == bytes, "all byte values must round-trip unchanged")
    }

    func testRejects31ByteInputWithInvalidLength() {
        assertInvalidLength(input: Data(repeating: 0xA5, count: 31), actual: 31)
    }

    func testRejects33ByteInputWithInvalidLength() {
        assertInvalidLength(input: Data(repeating: 0xA5, count: 33), actual: 33)
    }

    func testRejectsOtherInvalidLengthsWithActualCount() {
        for count in [0, 1, 16, 64] {
            assertInvalidLength(input: Data(repeating: 0xA5, count: count), actual: count)
        }
    }

    private func assertInvalidLength(
        input: Data,
        actual: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try PayloadKey(bytes: input), file: file, line: line) { error in
            XCTAssertEqual(
                error as? PayloadKey.Error,
                PayloadKey.Error.invalidLength(expected: 32, actual: actual),
                file: file,
                line: line
            )
        }
    }
}
