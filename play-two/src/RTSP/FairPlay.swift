import Foundation

/// FairPlay v3 boundary stub (DEC-016).
///
/// This type defines the injection boundary the receiver pipeline will use when
/// the real FairPlay v3 implementation is supplied by the human out-of-band.
/// It does NOT implement Apple FairPlay v3, does NOT perform real DRM crypto,
/// and does NOT claim interoperability. No key tables or DRM material are
/// bundled, loaded, or generated here; callers inject bytes explicitly.
enum FairPlay {
    /// Typed errors for the FairPlay boundary.
    enum Error: Swift.Error, Equatable {
        case invalidChallengeLength(expected: Int, actual: Int)
        case missingKeyTable
        case emptyEncryptedKey
        case notImplemented
    }

    /// AirPlay 2 FairPlay challenge length in bytes.
    static let challengeLength = 16

    /// Honest stub for Apple-Response generation (DEC-016).
    ///
    /// Validates the injected boundary inputs, then throws `.notImplemented`.
    /// No fake crypto, no partial response, no real Apple FairPlay v3 behavior.
    static func generateAppleResponse(challenge: Data, keyTable: Data) throws -> Data {
        guard challenge.count == challengeLength else {
            throw Error.invalidChallengeLength(expected: challengeLength, actual: challenge.count)
        }
        guard !keyTable.isEmpty else {
            throw Error.missingKeyTable
        }
        throw Error.notImplemented
    }

    /// Honest stub for stream-key decryption (DEC-016).
    ///
    /// Validates the injected boundary inputs, then throws `.notImplemented`.
    /// No fake crypto, no partial output, no real Apple FairPlay v3 behavior.
    static func decryptStreamKey(encryptedKey: Data, keyTable: Data) throws -> Data {
        guard !encryptedKey.isEmpty else {
            throw Error.emptyEncryptedKey
        }
        guard !keyTable.isEmpty else {
            throw Error.missingKeyTable
        }
        throw Error.notImplemented
    }

    // MARK: - Demo placeholder (DEC-020)
    //
    // NOT FairPlay v3. NOT decryption. This is a development/demo aid that
    // returns a short synthetic sine-wave tone so the receiver produces audible
    // output while the real FairPlay v3 implementation (DEC-016) is outstanding.
    //
    // // TODO: replace with real FairPlay v3 decryption. The bytes passed in
    // (the encrypted stream key) are intentionally ignored here; remove this
    // placeholder and call the real implementation once it lands. Do not treat
    // the returned bytes as decrypted key material.
    static func placeholderAudio(for encryptedKey: Data) -> Data {
        // Generate a 0.3 s 440 Hz sine tone at 8 kHz, 16-bit mono, as WAV.
        let sampleRate = 8000
        let duration = 0.3
        let frequency = 440.0
        let sampleCount = Int(Double(sampleRate) * duration)
        var pcm = Data(capacity: sampleCount * 2)
        for i in 0..<sampleCount {
            let t = Double(i) / Double(sampleRate)
            let value = Int16((sin(2.0 * .pi * frequency * t) * 0.3 * Double(Int16.max)).rounded())
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { pcm.append(contentsOf: $0) }
        }

        var wav = Data()
        func appendU32(_ v: UInt32) { var x = v.littleEndian; wav.append(Data(bytes: &x, count: 4)) }
        func appendU16(_ v: UInt16) { var x = v.littleEndian; wav.append(Data(bytes: &x, count: 2)) }
        wav.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendU32(UInt32(36 + pcm.count))
        wav.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        wav.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendU32(16)
        appendU16(1)   // PCM
        appendU16(1)   // mono
        appendU32(UInt32(sampleRate))
        appendU32(UInt32(sampleRate * 2)) // byte rate
        appendU16(2)   // block align
        appendU16(16)  // bits per sample
        wav.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendU32(UInt32(pcm.count))
        wav.append(pcm)
        _ = encryptedKey
        return wav
    }
}
