import CryptoKit
import Foundation

/// Errors thrown by `HAPPairVerify.Session.seal` and `HAPPairVerify.Session.open`.
enum HAPPairVerifyError: Error, Equatable {
    /// The session key is armed only by request 2; sealing or opening before
    /// that has nothing to encrypt or decrypt with.
    case keyNotArmed
}

/// The accessory-side `POST /pair-verify` state (TASK-019).
///
/// One `Session` per exchange: the route's request-1 branch constructs
/// `Session(clientA:)` and answers with `b` (TLV type 2); the request-2
/// branch runs `verify(clientT:accessoryPublicKey:salt:)` and, on success,
/// the route answers with `proof` (TLV type 3), `sharedSecret` is derived,
/// `controlKeys` are derived, and `key` is armed to `controlKeys.writeKey`.
/// `seal`/`open` round-trip through CryptoKit's `ChaChaPoly` on the armed
/// key.
final class HAPPairVerify {

    /// One `POST /pair-verify` exchange between the accessory and the phone.
    ///
    /// The client's ephemeral public key `A_e` arrives on request 1 (TLV
    /// type 1); the accessory's ephemeral key pair is generated on
    /// construction and `b` (the accessory ephemeral public key, TLV type 2,
    /// 32 bytes) is the route's answer. Request 2 — the client proof `T`
    /// (TLV type 4) — verifies against `H(A_e ‖ B_e ‌‌‖ accessoryPublicKey ‌‌‖
    /// salt)`; on success `proof` is the server proof
    /// `H(A_e ‖ B_e ‌‌‖ accessoryPublicKey ‌‌‖ T)` (TLV type 3), `key` is
    /// armed to the derived write key, `controlKeys` holds both derived
    /// control-channel keys, and `sharedSecret` is the X25519 shared secret
    /// between the accessory ephemeral key and `A_e`; on failure the route
    /// answers 400 and nothing new is armed. Failure to verify the proof or
    /// derive the shared secret returns `nil`.
    final class Session {

        /// The accessory's ephemeral public key `B_e` — the route answers
        /// it on request 1 (TLV type 2, 32 bytes).
        let b: Data

        /// The server proof `H(A_e ‖ B_e ‌‌‖ accessoryPublicKey ‌‌‖ T)` —
        /// set on request 2; empty until then.
        var proof: Data

        /// The HAP control-channel write key — derived on request 2 after
        /// proof and shared-secret verification, `nil` until then.
        var key: Data?

        /// The derived HAP control-channel write/read keys — set on request 2
        /// after proof and shared-secret verification, `nil` until then.
        var controlKeys: HAPSecureChannel.ControlKeys?

        /// The X25519 shared secret between the accessory ephemeral private
        /// key and the client ephemeral public key `A_e` — derived on
        /// request 2, `nil` until proof and shared-secret verification succeed.
        var sharedSecret: Data?

        /// The client's ephemeral public key `A_e` from request 1 — the
        /// `A_e` of the two digests; held for request 2's verification.
        private let a: Data

        /// The accessory's ephemeral key pair, held internally.
        private let ephemeral: Curve25519.KeyAgreement.PrivateKey

        /// Creates the session for request 1: generates the accessory
        /// ephemeral key pair, keeps `clientA`, and derives `b`.
        convenience init(clientA: Data) {
            self.init(clientA: clientA, ephemeral: Curve25519.KeyAgreement.PrivateKey())
        }

        /// Creates the session for request 1 with a caller-supplied accessory
        /// ephemeral private key, so a known-answer test is deterministic.
        convenience init(clientA: Data, ephemeralPrivateKey: Data) throws {
            try self.init(
                clientA: clientA,
                ephemeral: Curve25519.KeyAgreement.PrivateKey(rawRepresentation: ephemeralPrivateKey)
            )
        }

        private init(clientA: Data, ephemeral: Curve25519.KeyAgreement.PrivateKey) {
            self.ephemeral = ephemeral
            a = clientA
            b = Data(ephemeral.publicKey.rawRepresentation)
            proof = Data()
        }

        /// Request 2: verify the client proof `T` against
        /// `H(A_e ‖ B_e ‌‌‖ accessoryPublicKey ‌‌‖ salt)`; on success derive
        /// the shared secret and control keys, arm `key`, set `proof` to the
        /// server proof, returning it. Nil when `T` does not verify or `A_e`
        /// cannot produce a shared secret — nothing new is armed.
        func verify(clientT: Data, accessoryPublicKey: Data, salt: Data) -> Data? {
            var expected = Data()
            expected.append(contentsOf: a)
            expected.append(contentsOf: b)
            expected.append(contentsOf: accessoryPublicKey)
            expected.append(contentsOf: salt)
            guard SRP.sha512(expected) == clientT else { return nil }

            // Fail closed: a verified proof is not enough. The invalid client
            // public key / key-agreement case must not arm proof, key,
            // sharedSecret or controlKeys with a missing secret.
            guard let clientPublicKey = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: a),
                  let agreement = try? ephemeral.sharedSecretFromKeyAgreement(with: clientPublicKey)
            else { return nil }

            let secret = agreement.withUnsafeBytes { Data($0) }
            let derivedControlKeys = HAPSecureChannel.deriveControlKeys(sharedSecret: secret)

            var proofInput = Data()
            proofInput.append(contentsOf: a)
            proofInput.append(contentsOf: b)
            proofInput.append(contentsOf: accessoryPublicKey)
            proofInput.append(contentsOf: clientT)
            let serverProof = SRP.sha512(proofInput)

            proof = serverProof
            sharedSecret = secret
            controlKeys = derivedControlKeys
            key = derivedControlKeys.writeKey
            return serverProof
        }

        /// Encrypts `plaintext` into a sealed payload through
        /// `ChaChaPoly` on the armed key. Throws
        /// `HAPPairVerifyError.keyNotArmed` before request 2 armed the key.
        func seal(_ plaintext: Data) throws -> Data {
            guard let key else { throw HAPPairVerifyError.keyNotArmed }
            return try ChaChaPoly.seal(plaintext, using: SymmetricKey(data: key)).combined
        }

        /// Decrypts a payload sealed by `seal` through `ChaChaPoly` on the
        /// armed key. Throws `HAPPairVerifyError.keyNotArmed` before
        /// request 2 armed the key; other failures (bytes that are not a
        /// sealed box) are CryptoKit's own errors.
        func open(_ sealed: Data) throws -> Data {
            guard let key else { throw HAPPairVerifyError.keyNotArmed }
            let box = try ChaChaPoly.SealedBox(combined: sealed)
            return try ChaChaPoly.open(box, using: SymmetricKey(data: key))
        }
    }
}
