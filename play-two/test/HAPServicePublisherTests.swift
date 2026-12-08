import Foundation
import XCTest
@testable import PlayTwo

/// Foundation `NetService` conformer for `HAPServicePublisher` (TASK-048).
///
/// No run loop is needed: these tests construct and inspect service
/// registration data without publishing or pumping events.
final class HAPServicePublisherTests: XCTestCase {

    /// The Foundation conformer registers `_hap._tcp` shape: domain, type,
    /// advertised name, listener port, TXT dictionary.
    func testMakeServiceCarriesTypeNamePortAndTXTWithoutPublishing() throws {
        let txtRecord = try XCTUnwrap(
            HAPTXTRecord(deviceID: "0A:1B:2C:3D:4E:5F", paired: true)
        ).dictionary

        let service = FoundationHAPServicePublisher.makeService(
            type: "_hap._tcp",
            name: "PlayTwo",
            port: 7000,
            txtRecord: txtRecord
        )

        XCTAssertEqual(service.domain, FoundationHAPServicePublisher.domain)
        XCTAssertEqual(service.type, "_hap._tcp")
        XCTAssertEqual(service.name, "PlayTwo")
        XCTAssertEqual(service.port, 7000)
        XCTAssertEqual(Self.stringTXTRecord(for: service), txtRecord)
    }

    /// Every HAP TXT value is encoded as UTF-8 under its original key; no key
    /// is dropped or renamed. Values are Bonjour `Data`, not pre-encoded
    /// `key=value` strings.
    func testTXTRecordDataRoundTripsEveryKeyAndValueAsUTF8() throws {
        let dictionary = try XCTUnwrap(
            HAPTXTRecord(deviceID: "AA:BB:CC:DD:EE:FF", paired: false)
        ).dictionary

        let data = FoundationHAPServicePublisher.txtRecordData(for: dictionary)
        let decoded = Self.decodedTXTRecord(data)

        XCTAssertEqual(decoded, dictionary.mapValues { Data($0.utf8) })
        XCTAssertEqual(Set(decoded.keys), Set(dictionary.keys))
    }

    /// The nine keys `HAPTXTRecord` produces are exactly what is advertised;
    /// the HAP TXT dictionary comes from `HAPTXTRecord`, not a second list.
    func testHAPTXTDictionaryFlowsThroughUnchanged() throws {
        let record = try XCTUnwrap(HAPTXTRecord(deviceID: "00:11:22:33:44:55", paired: true))

        let service = FoundationHAPServicePublisher.makeService(
            type: "_hap._tcp",
            name: "PlayTwo",
            port: 7000,
            txtRecord: record.dictionary
        )

        XCTAssertEqual(Self.stringTXTRecord(for: service), record.dictionary)
    }

    /// `withdraw` is safe when nothing is published, and repeated.
    func testWithdrawWhenNothingIsPublishedDoesNothing() {
        let publisher = FoundationHAPServicePublisher()
        publisher.withdraw()
        publisher.withdraw()
    }

    // MARK: - Helpers

    private static func decodedTXTRecord(_ data: Data) -> [String: Data] {
        NetService.dictionary(fromTXTRecord: data)
    }

    private static func stringTXTRecord(for service: NetService) -> [String: String] {
        guard let raw = service.txtRecordData() else { return [:] }
        return decodedTXTRecord(raw).mapValues { String(decoding: $0, as: UTF8.self) }
    }
}
