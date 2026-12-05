import Foundation

/// The 16-byte stream key produced by the FairPlay v3 session (TASK-036).
///
/// This is a validated carrier only: it does not encrypt, decrypt, derive or
/// synthesize anything. `PlayFairSession.decrypt(input:)` is the source; its
/// 16-byte output is wrapped here so the audio pipeline receives a typed key
/// instead of unvalidated `Data`.
///
/// The key bytes are opaque. Never log them.
struct StreamKey: Equatable {

    /// The only accepted key length, in bytes.
    static let keyLength = 16

    /// Errors raised while constructing a key.
    enum Error: Swift.Error, Equatable {
        /// The supplied data was not exactly ``keyLength`` bytes.
        case invalidLength(expected: Int, actual: Int)
    }

    /// The opaque 16-byte key material, unchanged from the decrypt output.
    let bytes: Data

    /// Wraps already-decrypted key material.
    ///
    /// - Parameter bytes: Exactly ``keyLength`` bytes, such as the output of
    ///   `PlayFairSession.decrypt(input:)`.
    /// - Throws: ``Error/invalidLength(expected:actual:)`` when the count is
    ///   not 16. Nothing is retained in that case.
    init(bytes: Data) throws {
        guard bytes.count == StreamKey.keyLength else {
            throw Error.invalidLength(expected: StreamKey.keyLength,
                                      actual: bytes.count)
        }
        self.bytes = bytes
    }
}
