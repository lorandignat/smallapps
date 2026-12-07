import Foundation

var failedCheckCount = 0

func check(_ name: String, _ condition: Bool) {
    print("check \(name)=\(condition)")
    if !condition { failedCheckCount += 1 }
}

func mirrorChild(_ name: String, _ object: Any) -> Any? {
    Mirror(reflecting: object).children.first { $0.label == name }?.value
}

func readCounter(_ channel: HAPSecureChannel) -> [UInt8] {
    guard let bytes = mirrorChild("readCounter", channel) as? [UInt8] else { return [] }
    return bytes
}

func receiveBufferCount(_ channel: HAPSecureChannel) -> Int {
    guard let data = mirrorChild("receiveBuffer", channel) as? Data else { return -1 }
    return data.count
}

func makeKey() -> Data {
    Data((0..<32).map { UInt8($0) })
}

// Criterion 1: two concatenated frames, one byte per call, ordered output, empty buffer.
do {
    let key = makeKey()
    let sender = HAPSecureChannel(readKey: key, writeKey: key)
    let receiver = HAPSecureChannel(readKey: key, writeKey: key)
    let firstPlaintext = Data("hello".utf8)
    let secondPlaintext = Data("world".utf8)
    let firstFrame = try sender.seal(firstPlaintext)
    let secondFrame = try sender.seal(secondPlaintext)
    var concatenated = firstFrame
    concatenated.append(secondFrame)

    var opened: [Data] = []
    for byte in concatenated {
        opened.append(contentsOf: try receiver.openFrames(Data([byte])))
    }

    check("criterion1_returnsExactlyTwo", opened.count == 2)
    check("criterion1_bothPlaintextsInOrder", opened == [firstPlaintext, secondPlaintext])
    check("criterion1_receiveBufferEmptyAtEnd", receiveBufferCount(receiver) == 0)
} catch {
    check("criterion1_noThrow", false)
}

// Criterion 2 probes. Distinguish helper verification from real wire verification.
do {
    let maximumFrameLength = 1 << 20
    let lengthByteCount = 2
    let atMaximum = maximumFrameLength - lengthByteCount
    let aboveMaximum = atMaximum + 1

    do {
        try HAPSecureChannel.validateDeclaredBodyLength(atMaximum)
        check("criterion2_helperAtMaximumDoesNotThrow", true)
    } catch {
        check("criterion2_helperAtMaximumDoesNotThrow", false)
    }

    do {
        try HAPSecureChannel.validateDeclaredBodyLength(aboveMaximum)
        check("criterion2_helperAboveMaximumThrows", false)
    } catch let error as HAPSecureChannelError {
        check("criterion2_helperAboveMaximumThrowsInvalidFrameLength", error == .invalidFrameLength)
    } catch {
        check("criterion2_helperAboveMaximumThrowsInvalidFrameLength", false)
    }

    let maximumValueOnTwoByteLittleEndianLengthField = 65_535
    let maximumActualTotalLengthOnWire = lengthByteCount + maximumValueOnTwoByteLittleEndianLengthField
    check("criterion2_wireMaximumBelowOneMiB", maximumActualTotalLengthOnWire < maximumFrameLength)

    let receiver = HAPSecureChannel(readKey: makeKey(), writeKey: makeKey())
    var rawMaximumWireFrame = Data([
        UInt8(maximumValueOnTwoByteLittleEndianLengthField & 0xFF),
        UInt8((maximumValueOnTwoByteLittleEndianLengthField >> 8) & 0xFF)
    ])
    rawMaximumWireFrame.append(Data(repeating: 0, count: maximumValueOnTwoByteLittleEndianLengthField))

    do {
        _ = try receiver.openFrames(rawMaximumWireFrame)
        check("criterion2_largestRealWireFrameDoesNotThrowInvalidFrameLength", false)
    } catch let error as HAPSecureChannelError {
        check("criterion2_largestRealWireFrameDoesNotThrowInvalidFrameLength", error != .invalidFrameLength)
    } catch {
        check("criterion2_largestRealWireFrameDoesNotThrowInvalidFrameLength", true)
    }

    check("criterion2_externalFrameAboveMaximumCannotBeConstructed", maximumValueOnTwoByteLittleEndianLengthField + lengthByteCount < maximumFrameLength)
}

// Criterion 3: tampered frame throws; read counter unchanged; original valid frame still opens.
do {
    let key = makeKey()
    let sender = HAPSecureChannel(readKey: key, writeKey: key)
    let receiver = HAPSecureChannel(readKey: key, writeKey: key)
    let plaintext = Data("hello".utf8)
    let validFrame = try sender.seal(plaintext)

    var tamperedFrame = validFrame
    let lastTagByte = tamperedFrame.index(before: tamperedFrame.endIndex)
    tamperedFrame[lastTagByte] ^= 1

    let counterBefore = readCounter(receiver)
    var didThrow = false
    do {
        _ = try receiver.openFrames(tamperedFrame)
    } catch {
        didThrow = true
    }
    let counterAfterFailure = readCounter(receiver)

    check("criterion3_tamperedFrameThrows", didThrow)
    check("criterion3_readCounterSnapshotNonEmpty", counterBefore.count == 12)
    check("criterion3_readCounterUnchanged", counterAfterFailure == counterBefore)

    let opened = try receiver.openFrames(validFrame)
    let counterAfterSuccess = readCounter(receiver)
    check("criterion3_nextValidFrameOpens", opened == [plaintext])
    check("criterion3_readCounterAdvancesOnlyAfterValidFrame", counterAfterSuccess != counterBefore)
} catch {
    check("criterion3_noUnexpectedThrowAfterFailure", false)
}

print("FAILED_CHECK_COUNT=\(failedCheckCount)")
if failedCheckCount == 0 {
    print("ALL_CHECKS_PASSED")
} else {
    print("CHECKS_FAILED")
}
