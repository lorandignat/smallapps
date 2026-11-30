import Foundation
import AudioToolbox

/// Stateless Apple Lossless (ALAC) audio-frame -> PCM decoder backed by
/// AudioToolbox (`AudioConverter`, the CoreAudio API; no new dependency,
/// DEC-021; AudioToolbox ships with the iOS SDK).
///
/// `decode(_:)` takes one raw ALAC packet ("audio frame"; no container, no
/// `AudioStreamPacketDescription` wrapper supplied by the caller) and returns
/// 16-bit signed little-endian PCM, interleaved. Each call builds a fresh
/// `AudioConverter` and disposes it; nothing is kept between calls.
///
/// ## Stream format assumed for the ALAC packet
///
/// Raw ALAC packets do not carry sample rate / channel count / bit depth —
/// those live in the stream's ALAC "magic cookie". Since `decode(_:)` receives
/// only packet bytes, the decoder uses a fixed cookie matching AirPlay's
/// default ALAC stream:
///
///   - sample rate: 44100 Hz
///   - channels:    1 (mono)
///   - bit depth:   16-bit source PCM
///   - frameLength: 4096 frames per packet (ALAC default; partial packets
///                  override via the in-packet partial-frame count)
///
/// See `ALACMagicCookieDescription.txt` (Apple Lossless Format "Magic Cookie"
/// Description) and `ALACAudioTypes.h` `ALACSpecificConfig`.
public struct ALACDecoder {

    public enum Error: Swift.Error, Equatable {
        /// Input `Data` was empty.
        case emptyInput
        /// Frame is not a valid ALAC packet, AudioToolbox rejected it, or the
        /// decoded output was not exactly the full frame. No partial output is
        /// produced — `decode` either returns complete PCM or throws.
        case invalidFrame
    }

    // ALAC stream parameters (fixed; raw packets carry no cookie).
    private static let sampleRate: Double = 44100
    private static let channelCount: Int = 1
    private static let bitDepth: Int = 16
    private static let framesPerPacket: UInt32 = 4096

    // ALACSpecificConfig defaults (see ALACMagicCookieDescription.txt).
    private static let pb: UInt8 = 40
    private static let mb: UInt8 = 10
    private static let kb: UInt8 = 14
    private static let maxRun: UInt16 = 255

    // Element tags (Apple `ELEMENT_TYPE`, ALACBitUtilities.h); 3-bit tag.
    private static let tagSingleChannelElement: UInt32 = 0   // ID_SCE

    private static let bytesPerSample: Int = 2               // 16-bit PCM

    public init() {}

    /// Decode one raw ALAC packet to 16-bit little-endian PCM.
    ///
    /// - Throws `ALACDecoder.Error.emptyInput` for empty input.
    /// - Throws `ALACDecoder.Error.invalidFrame` for a malformed/corrupt frame,
    ///   an AudioToolbox conversion error, or incomplete output. Nothing is
    ///   returned in that case.
    public static func decode(_ frame: Data) throws -> Data {
        guard !frame.isEmpty else { throw Error.emptyInput }

        // Structural pre-check + self-described output length. AudioToolbox
        // remains the authority on actual decoding; this only rejects frames
        // that cannot possibly be valid and recovers the frame count.
        let expectedFrames = try inspectHeader(frame)

        // Input: Apple Lossless packet stream. `mBitsPerChannel` is 0 for
        // kAudioFormatAppleLossless; source depth (16) is carried by
        // `kAppleLosslessFormatFlag_16BitSourceData` + the magic cookie.
        var inputASBD = AudioStreamBasicDescription()
        inputASBD.mSampleRate = sampleRate
        inputASBD.mFormatID = kAudioFormatAppleLossless
        inputASBD.mFormatFlags = kAppleLosslessFormatFlag_16BitSourceData
        inputASBD.mBytesPerPacket = 0
        inputASBD.mFramesPerPacket = framesPerPacket
        inputASBD.mBytesPerFrame = 0
        inputASBD.mChannelsPerFrame = UInt32(channelCount)
        inputASBD.mBitsPerChannel = 0
        inputASBD.mReserved = 0

        // Output: interleaved signed 16-bit little-endian PCM.
        var outputASBD = AudioStreamBasicDescription()
        outputASBD.mSampleRate = sampleRate
        outputASBD.mFormatID = kAudioFormatLinearPCM
        outputASBD.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked
        outputASBD.mBytesPerPacket = UInt32(bytesPerSample * channelCount)
        outputASBD.mFramesPerPacket = 1
        outputASBD.mBytesPerFrame = UInt32(bytesPerSample * channelCount)
        outputASBD.mChannelsPerFrame = UInt32(channelCount)
        outputASBD.mBitsPerChannel = UInt32(bitDepth)
        outputASBD.mReserved = 0

        var converter: AudioConverterRef?
        guard AudioConverterNew(&inputASBD, &outputASBD, &converter) == noErr,
              let converter = converter else { throw Error.invalidFrame }
        defer { AudioConverterDispose(converter) }

        // ALAC magic cookie: 24-byte big-endian ALACSpecificConfig.
        var cookie = makeMagicCookie()
        let cookieStatus = cookie.withUnsafeBytes { raw -> OSStatus in
            guard let base = raw.baseAddress else { return OSStatus(-1) }
            return AudioConverterSetProperty(
                converter, kAudioConverterDecompressionMagicCookie,
                UInt32(raw.count), base)
        }
        guard cookieStatus == noErr else { throw Error.invalidFrame }

        // Packet description for this single input packet.
        let packetDescription = AudioStreamPacketDescription(
            mStartOffset: 0,
            mVariableFramesInPacket: UInt32(expectedFrames),
            mDataByteSize: UInt32(frame.count))

        // Own a mutable copy of the packet for the duration of conversion.
        var packetBytes = [UInt8](frame)

        // Output PCM buffer: exactly `expectedFrames`, plus slack; nothing
        // partial is ever returned.
        let outputCapacityFrames = expectedFrames + Int(framesPerPacket)
        let outputByteCapacity = outputCapacityFrames * channelCount * bytesPerSample
        var outputBytes = [UInt8](repeating: 0, count: outputByteCapacity)
        var ioOutputDataPacketSize: UInt32 = UInt32(outputCapacityFrames)

        let totalSampleBytes = expectedFrames * channelCount * bytesPerSample

        let convertStatus: OSStatus = packetBytes.withUnsafeMutableBytes { packetRaw -> OSStatus in
            guard let packetBase = packetRaw.baseAddress else { return OSStatus(-1) }
            return outputBytes.withUnsafeMutableBytes { outputRaw -> OSStatus in
                guard let outputBase = outputRaw.baseAddress else { return OSStatus(-1) }
                var outputBufferList = AudioBufferList(
                    mNumberBuffers: 1,
                    mBuffers: CoreAudioTypes.AudioBuffer(
                        mNumberChannels: UInt32(channelCount),
                        mDataByteSize: UInt32(outputByteCapacity),
                        mData: outputBase))
                var context = ConverterInputContext(
                    data: packetBase,
                    dataByteSize: UInt32(frame.count),
                    packetDescription: packetDescription,
                    supplied: false)
                return withUnsafeMutablePointer(to: &context) { contextPtr in
                    AudioConverterFillComplexBuffer(
                        converter, alacConverterInputProc, contextPtr,
                        &ioOutputDataPacketSize, &outputBufferList, nil)
                }
            }
        }

        guard convertStatus == noErr else { throw Error.invalidFrame }

        // Require a complete, exactly-sized frame; no partial output.
        let producedFrames = Int(ioOutputDataPacketSize)
        guard producedFrames == expectedFrames else { throw Error.invalidFrame }
        guard totalSampleBytes == producedFrames * channelCount * bytesPerSample else { throw Error.invalidFrame }

        return outputBytes.withUnsafeBytes { raw -> Data in
            guard let base = raw.baseAddress else { return Data() }
            return Data(bytes: base, count: totalSampleBytes)
        }
    }

    // MARK: - ALAC header inspection (Apple ALACDecoder::Decode bit layout)

    /// Validates the mono single-channel-element header and returns the number
    /// of PCM frames this packet yields.
    ///
    /// Bit layout (Apple `ALACDecoder.cpp`, MSB-first; see `ALACBitUtilities`):
    ///   3-bit tag | 4-bit elementInstanceTag | 12 unused (must be 0) |
    ///   4-bit headerByte { partialFrame(1), bytesShifted(2), escapeFlag(1) } |
    ///   [partialFrame -> 32-bit numSamples] | ...
    /// `chanBits = bitDepth - bytesShifted*8`; `bytesShifted == 3` is invalid.
    /// Compressed (escapeFlag=0) and uncompressed (escapeFlag=1) packets are
    /// both passed through to AudioToolbox; only header sanity is checked here.
    private static func inspectHeader(_ frame: Data) throws -> Int {
        var reader = BitReader(frame)

        let tag = try reader.read(3)
        guard tag == tagSingleChannelElement else { throw Error.invalidFrame }

        _ = try reader.read(4)                       // elementInstanceTag

        let unusedHeader = try reader.read(12)
        guard unusedHeader == 0 else { throw Error.invalidFrame }

        let headerByte = try reader.read(4)
        let partialFrame = (headerByte >> 3) & 0x1
        let bytesShifted = (headerByte >> 1) & 0x3
        guard bytesShifted != 3 else { throw Error.invalidFrame }

        let frames: Int
        if partialFrame == 1 {
            let count = try reader.read(32)          // numSamples (32-bit)
            guard count >= 1 else { throw Error.invalidFrame }
            frames = Int(count)
        } else {
            frames = Int(framesPerPacket)
        }

        // Sanity bound; AudioToolbox does the authoritative decode.
        guard frames >= 1, frames <= 1 << 20 else { throw Error.invalidFrame }

        return frames
    }

    // MARK: - ALAC magic cookie

    /// 24-byte big-endian `ALACSpecificConfig`.
    private static func makeMagicCookie() -> Data {
        var cookie = Data()
        cookie.reserveCapacity(24)

        appendUInt32BE(framesPerPacket, &cookie)      // frameLength
        cookie.append(0)                              // compatibleVersion (must be 0)
        cookie.append(UInt8(bitDepth))                // bitDepth (16)
        cookie.append(pb)                             // pb (40)
        cookie.append(mb)                             // mb (10)
        cookie.append(kb)                             // kb (14)
        cookie.append(UInt8(channelCount))            // numChannels (1)
        appendUInt16BE(maxRun, &cookie)               // maxRun (255)
        appendUInt32BE(0, &cookie)                    // maxFrameBytes (0 = unknown)
        appendUInt32BE(0, &cookie)                    // avgBitRate (0 = unknown)
        appendUInt32BE(UInt32(sampleRate), &cookie)   // sampleRate (44100)
        return cookie
    }

    private static func appendUInt32BE(_ value: UInt32, _ data: inout Data) {
        data.append(UInt8((value >> 24) & 0xFF))
        data.append(UInt8((value >> 16) & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8(value & 0xFF))
    }

    private static func appendUInt16BE(_ value: UInt16, _ data: inout Data) {
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8(value & 0xFF))
    }

    // MARK: - Minimal MSB-first bit reader (mirrors Apple `BitBuffer`)

    private struct BitReader {
        private let bytes: [UInt8]
        private var bitPos: Int = 0

        init(_ data: Data) { self.bytes = [UInt8](data) }

        mutating func read(_ count: Int) throws -> UInt32 {
            guard count >= 0, count <= 32, bitPos + count <= bytes.count * 8 else {
                throw Error.invalidFrame
            }
            var value: UInt32 = 0
            for _ in 0..<count {
                let byte = bytes[bitPos >> 3]
                let bit = UInt32((byte >> UInt8(7 - (bitPos & 7))) & 1)
                value = (value << 1) | bit
                bitPos += 1
            }
            return value
        }
    }
}

/// Context handed to the CoreAudio input callback for one conversion.
private struct ConverterInputContext {
    var data: UnsafeMutableRawPointer
    var dataByteSize: UInt32
    var packetDescription: AudioStreamPacketDescription
    var supplied: Bool
}

/// CoreAudio pull callback: supplies exactly one input packet, then signals
/// end-of-data. `kAudioConverterErr_UnspecifiedError` is never returned; on
/// repeated calls after the single packet, zero packets are reported.
private func alacConverterInputProc(
    _ inAudioConverter: AudioConverterRef,
    _ ioNumberDataPackets: UnsafeMutablePointer<UInt32>,
    _ ioData: UnsafeMutablePointer<AudioBufferList>,
    _ outDataPacketDescription: UnsafeMutablePointer<UnsafeMutablePointer<AudioStreamPacketDescription>?>?,
    _ inUserData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let inUserData = inUserData else {
        ioNumberDataPackets.pointee = 0
        return OSStatus(-1)
    }
    let context = inUserData.assumingMemoryBound(to: ConverterInputContext.self)
    if context.pointee.supplied {
        ioNumberDataPackets.pointee = 0
        return noErr
    }
    context.pointee.supplied = true
    ioNumberDataPackets.pointee = 1
    ioData.pointee.mNumberBuffers = 1
    ioData.pointee.mBuffers.mNumberChannels = 1
    ioData.pointee.mBuffers.mDataByteSize = context.pointee.dataByteSize
    ioData.pointee.mBuffers.mData = context.pointee.data
    if let outDataPacketDescription = outDataPacketDescription {
        context.pointee.packetDescription.mStartOffset = 0
        withUnsafeMutablePointer(to: &context.pointee.packetDescription) { descPtr in
            outDataPacketDescription.pointee = descPtr
        }
    }
    return noErr
}
