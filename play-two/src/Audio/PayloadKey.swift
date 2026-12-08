import Foundation

/// An opaque 32-byte key used to authenticate stream payloads.
///
/// The key bytes are stored unchanged and are never logged. The separate type
/// keeps payload keys distinct from shorter FairPlay keys.
struct PayloadKey: Equatable {

    /// The only accepted key length, in bytes.
    static let keyLength = 32

    /// Errors raised while constructing a payload key.
    enum Error: Swift.Error, Equatable {
        /// The supplied data was not exactly ``keyLength`` bytes.
        case invalidLength(expected: Int, actual: Int)
    }

    /// The opaque key material, unchanged from the supplied data.
    let bytes: Data

    /// Wraps an already-obtained 32-byte payload key.
    ///
    /// - Parameter bytes: Exactly ``keyLength`` bytes.
    /// - Throws: ``Error/invalidLength(expected:actual:)`` when the count is
    ///   not 32. Nothing is retained in that case.
    init(bytes: Data) throws {
        guard bytes.count == PayloadKey.keyLength else {
            throw Error.invalidLength(expected: PayloadKey.keyLength,
                                      actual: bytes.count)
        }
        self.bytes = bytes
    }
}
