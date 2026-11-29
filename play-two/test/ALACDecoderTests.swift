import XCTest
@testable import PlayTwo

/// Known-answer tests for `ALACDecoder.decode(_:)`.
///
/// Fixture provenance (REAL ALAC packet from a REAL encoder; NOT handcrafted;
/// NOT captured from `ALACDecoder` itself; synthetic known-PCM *input* only):
///
///   Source encoder: Apple `afconvert` (Audio File Convert 2.0), Apple Lossless
///   ('alac') output in CAF ('caff'), run on macOS 12.7.6 / Xcode 14.2:
///
///       afconvert -f caff -d alac in16.wav out16.caf
///
///   `in16.wav` = 16-frame mono 44.1 kHz signed 16-bit PCM containing exactly
///   the 16 samples in `originalSamples` (ground truth chosen independently of
///   the encoder and decoder; little-endian s16; NOT derived from any decoder
///   output). ALAC is lossless, so the packet must reconstruct those samples
///   bit-exactly.
///
///   Packet extraction: first audio packet read from `out16.caf` with CoreAudio
///   `AudioFileReadPacketData` (packet table `kAudioFilePropertyPacketTableInfo`
///   reports mNumberPackets=1 for the packet payload; mNumberValidFrames=16;
///   mPrimingFrames=0; remainder trimmed by the container, but the raw packet
///   itself is self-describing): a 40-byte packet, mono / 44100 Hz / 16-bit
///   source, Apple ALAC single-channel element ID_SCE, partialFrame=1,
///   numSamples=16. Container `kuki` magic cookie observed:
///   00001000 00 10 28 0a 0e 01 00ff 00000028 00000d75 0000ac44
///   (frameLength=4096, ver=0, bitDepth=16, pb=40, mb=10, kb=14, numChannels=1,
///   maxRun=255, maxFrameBytes=40, avgBitRate=3445, sampleRate=44100).
///
///   Encoded packet (base64): see `alacFrameB64`.
///   Expected PCM: the exact original 16 samples as signed 16-bit little-endian
///   mono (`expectedPCMHex`); NOT read back from this decoder.
final class ALACDecoderTests: XCTestCase {

    /// Original known PCM input samples (Int16, mono). Ground truth.
    /// [0,1,-1,2,-2,100,-100,1000,-1000,32767,-32768,12345,-12345,8192,-8192,256]
    private let originalSamples: [Int16] = [
        0, 1, -1, 2, -2, 100, -100, 1000, -1000, 32767, -32768, 12345, -12345, 8192, -8192, 256,
    ]

    /// REAL 40-byte ALAC packet from `afconvert` (see provenance above).
    private let alacFrameB64 = "AAASAAAAIAAAAAP//gAF//wAyf84B9H4MP//AABgc5+OQAHAAAIBwA=="

    /// Expected PCM = `originalSamples` as signed 16-bit little-endian mono.
    private let expectedPCMHex = "00000100ffff0200feff64009cffe80318fcff7f00803930c7cf002000e00001"

    private func alacFrame() -> Data {
        guard let data = Data(base64Encoded: alacFrameB64) else {
            fatalError("fixture base64 is invalid")
        }
        return data
    }

    private func expectedPCM() -> Data { hexData(expectedPCMHex) }

    // MARK: - 1. Known-answer: real ALAC frame decodes to exactly the expected PCM

    func testDecodesAlacFrameToExactPCM() throws {
        let decoded = try ALACDecoder.decode(alacFrame())
        XCTAssertEqual(decoded, expectedPCM())
        // And it equals the independently-known original input samples.
        XCTAssertEqual(decoded, originalSamplesLE())
    }

    // MARK: - 2. Corrupted frame throws invalidFrame and produces no partial output

    func testCorruptedFrameThrowsInvalidFrame() {
        var corrupted = alacFrame()
        // Flip a bit inside the 12-bit "unused" header field, which Apple's
        // ALACDecoder requires to be zero -> structurally invalid ALAC packet.
        corrupted[corrupted.startIndex] = corrupted[corrupted.startIndex] | 0x01

        XCTAssertThrowsError(try ALACDecoder.decode(corrupted)) { error in
            XCTAssertEqual(error as? ALACDecoder.Error, .invalidFrame)
        }
    }

    // MARK: - 3. Empty input throws emptyInput

    func testEmptyInputThrowsEmptyInput() {
        XCTAssertThrowsError(try ALACDecoder.decode(Data())) { error in
            XCTAssertEqual(error as? ALACDecoder.Error, .emptyInput)
        }
    }

    // MARK: - helpers

    private func originalSamplesLE() -> Data {
        var data = Data()
        for s in originalSamples {
            data.append(UInt8(truncatingIfNeeded: s))
            data.append(UInt8(truncatingIfNeeded: s >> 8))
        }
        return data
    }

    private func hexData(_ hex: String) -> Data {
        var data = Data()
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            let byte = UInt8(hex[index..<next], radix: 16) ?? 0
            data.append(byte)
            index = next
        }
        return data
    }
}
