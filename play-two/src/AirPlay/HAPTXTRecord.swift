import CryptoKit
import Foundation

/// The `_hap._tcp` Bonjour TXT record (FEAT-012).
///
/// Nine keys are advertised: `id`, `md`, `pv`, `c#`, `s#`, `ff`, `ci`, `sf`
/// and `sh`. The values are the placeholders aligned with the HAP speaker
/// shape; `sf` tracks whether the accessory is paired and `sh` is the HAP
/// setup hash. No extra fields are published.
struct HAPTXTRecord: Equatable {

    /// Setup ID mixed into ``setupHash(deviceID:)``. Four characters; not the
    /// pairing setup code (`HAPServer.setupCode`).
    static let setupID = "PLAY"

    /// `md` — accessory model.
    static let model = "AudioAccessory1,1"

    /// `pv` — HAP protocol version.
    static let protocolVersion = "1.1"

    /// `c#` — current configuration number.
    static let configurationNumber = "1"

    /// `s#` — current state number.
    static let stateNumber = "1"

    /// `ff` — feature flags.
    static let featureFlags = "0"

    /// `ci` — accessory category identifier; `34` is speaker (see FEAT-012
    /// Notes).
    static let accessoryCategory = "34"

    /// Canonical `AA:BB:CC:DD:EE:FF` accessory device id, advertised as `id`
    /// and mixed into `sh`.
    let deviceID: String

    /// Whether the accessory is paired; `sf` is `"0"` paired, `"1"` unpaired.
    let paired: Bool

    /// Builds the record, or `nil` when `deviceID` is not a valid canonical
    /// `AA:BB:CC:DD:EE:FF` device id. No record is produced for an invalid id.
    init?(deviceID: String, paired: Bool = false) {
        guard DeviceIdentity.isValidDeviceID(deviceID) else { return nil }
        self.deviceID = deviceID
        self.paired = paired
    }

    /// `sh`: base64 of the first four bytes of SHA-512 over UTF-8
    /// `setupID + deviceID`.
    static func setupHash(deviceID: String) -> String {
        let input = Data((setupID + deviceID).utf8)
        let digest = SHA512.hash(data: input)
        return Data(digest.prefix(4)).base64EncodedString()
    }

    /// The TXT dictionary Bonjour carries: exactly the nine HAP keys, every
    /// value non-empty.
    var dictionary: [String: String] {
        [
            "id": deviceID,
            "md": Self.model,
            "pv": Self.protocolVersion,
            "c#": Self.configurationNumber,
            "s#": Self.stateNumber,
            "ff": Self.featureFlags,
            "ci": Self.accessoryCategory,
            "sf": paired ? "0" : "1",
            "sh": Self.setupHash(deviceID: deviceID),
        ]
    }
}
