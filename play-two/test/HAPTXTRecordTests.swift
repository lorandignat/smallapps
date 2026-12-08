import Foundation
import XCTest
@testable import PlayTwo

/// The `_hap._tcp` HAP TXT record contract (TASK-047, FEAT-012).
final class HAPTXTRecordTests: XCTestCase {

    /// Criterion 1: known answer. `sh` is base64 of the first four bytes of
    /// SHA-512 over UTF-8 `setupID + deviceID`, `setupID == "PLAY"`. The
    /// expected `ntbrEA==` was computed independently (SHA-512 + base64 over
    /// `"PLAY" + "AA:BB:CC:DD:EE:FF"`, first four digest bytes `9e d6 eb 10`).
    func testSetupHashKnownAnswer() throws {
        XCTAssertEqual(HAPTXTRecord.setupID, "PLAY")

        let sh = HAPTXTRecord.setupHash(deviceID: "AA:BB:CC:DD:EE:FF")
        XCTAssertEqual(sh, "ntbrEA==")

        let record = try XCTUnwrap(HAPTXTRecord(deviceID: "AA:BB:CC:DD:EE:FF"))
        XCTAssertEqual(record.dictionary["sh"], "ntbrEA==")
    }

    /// Criterion 2: a valid device id builds a dictionary with all nine keys,
    /// each non-empty; `id`, `md`, `pv`, `c#`, `s#`, `ff`, `ci` hold their
    /// pinned values and `ci == "34"`.
    func testValidDeviceIDHasAllNineNonEmptyKeysAndPinnedValues() throws {
        let deviceID = "0A:1B:2C:3D:4E:5F"
        let record = try XCTUnwrap(HAPTXTRecord(deviceID: deviceID))
        let dictionary = record.dictionary

        XCTAssertEqual(
            Set(dictionary.keys),
            ["id", "md", "pv", "c#", "s#", "ff", "ci", "sf", "sh"]
        )
        XCTAssertEqual(dictionary.count, 9)
        for (key, value) in dictionary {
            XCTAssertFalse(value.isEmpty, "\(key) is empty")
        }

        XCTAssertEqual(dictionary["id"], deviceID)
        XCTAssertEqual(dictionary["md"], "AudioAccessory1,1")
        XCTAssertEqual(dictionary["pv"], "1.1")
        XCTAssertEqual(dictionary["c#"], "1")
        XCTAssertEqual(dictionary["s#"], "1")
        XCTAssertEqual(dictionary["ff"], "0")
        XCTAssertEqual(dictionary["ci"], "34")
        XCTAssertEqual(dictionary["sf"], "1")
        XCTAssertEqual(
            dictionary["sh"],
            HAPTXTRecord.setupHash(deviceID: deviceID)
        )
    }

    /// Criterion 2, `sf`: `"0"` when paired, `"1"` when not.
    func testSFTracksPaired() throws {
        let deviceID = "0A:1B:2C:3D:4E:5F"

        let paired = try XCTUnwrap(HAPTXTRecord(deviceID: deviceID, paired: true))
        XCTAssertEqual(paired.dictionary["sf"], "0")

        let unpaired = try XCTUnwrap(HAPTXTRecord(deviceID: deviceID, paired: false))
        XCTAssertEqual(unpaired.dictionary["sf"], "1")

        let defaulted = try XCTUnwrap(HAPTXTRecord(deviceID: deviceID))
        XCTAssertEqual(defaulted.dictionary["sf"], "1")
    }

    /// Criterion 3: an invalid device id produces `nil`; no record is built.
    func testInvalidDeviceIDsProduceNoRecord() {
        let invalid = [
            "",
            "AA:BB:CC:DD:EE",
            "AA:BB:CC:DD:EE:FF:00",
            "AA:BB:CC:DD:EE:F",
            "AA:BB:CC:DD:EE:FFF",
            "AA:BB:CC:DD:EE:GG",
            "aa:bb:cc:dd:ee:ff",
            "AA-BB-CC-DD-EE-FF",
            " AA:BB:CC:DD:EE:FF",
            "AA:BB:CC:DD:EE:FF ",
            "AA::BB:CC:DD:EE:FF",
            "ZZ:BB:CC:DD:EE:FF",
        ]
        for deviceID in invalid {
            XCTAssertNil(HAPTXTRecord(deviceID: deviceID), deviceID)
        }
    }

    /// Valid canonical ids are accepted.
    func testValidDeviceIDsProduceRecords() {
        let valid = [
            "AA:BB:CC:DD:EE:FF",
            "0A:1B:2C:3D:4E:5F",
            "00:00:00:00:00:00",
            "FF:FF:FF:FF:FF:FF",
        ]
        for deviceID in valid {
            XCTAssertNotNil(HAPTXTRecord(deviceID: deviceID), deviceID)
        }
    }
}
