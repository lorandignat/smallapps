import Foundation

/// Entry point for the FairPlay C session and the demo audio fallback.
enum FairPlay {
    typealias Session = PlayFairSession
    typealias Error = PlayFairSession.Error

    // MARK: - Demo placeholder (DEC-020)
    //
    // NOT decryption. This development aid returns a short synthetic tone.
    // The encrypted key is intentionally ignored and is never returned.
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
