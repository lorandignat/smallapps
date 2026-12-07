import CryptoKit
import Foundation

var failed = 0

func check(_ name: String, _ condition: Bool) {
    print("\(name)=\(condition ? "true" : "false")")
    if !condition { failed += 1 }
}

func independentlySealedFrame(
    _ plaintext: Data,
    key: SymmetricKey,
    nonceBytes: [UInt8]
) throws -> Data {
    let sealedBox = try ChaChaPoly.seal(
        plaintext,
        using: key,
        nonce: ChaChaPoly.Nonce(data: Data(nonceBytes))
    )
    var body = Data()
    body.append(contentsOf: sealedBox.ciphertext)
    body.append(contentsOf: sealedBox.tag)
    let length = body.count
    var frame = Data([UInt8(length & 0xFF), UInt8((length >> 8) & 0xFF)])
    frame.append(contentsOf: body)
    return frame
}

let keyData = Data((0..<32).map { UInt8($0) })
let key = SymmetricKey(data: keyData)
let p = Data("hello".utf8)
check("plaintextIsFiveBytes", p.count == 5)

// Criterion 1: exact 2 + 21 output, LE 21 body length, 5 ciphertext + 16 tag, round trip.
let channel1 = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let frame5 = try channel1.seal(p)
check("fiveByteTotalIs23", frame5.count == 23)
check("fiveByteLengthPrefixIs15_00", Array(frame5.prefix(2)) == [0x15, 0x00])
let body5 = frame5.dropFirst(2)
check("fiveByteBodyIs21", body5.count == 21)
check("fiveByteCiphertextIs5TagIs16", body5.count - 16 == p.count && body5.count - p.count == 16)
let length5 = Int(frame5[0]) | (Int(frame5[1]) << 8)
check("fiveByteLengthFieldIsBodyLength", length5 == body5.count && frame5.count == length5 + 2)
check("fiveByteOpenReturnsExactPlaintext", try channel1.open(frame5) == p)

// Criterion 2: two seals differ, in-order opens both return plaintext.
let channel2 = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let first = try channel2.seal(p)
let second = try channel2.seal(p)
check("twoSealsDiffer", first != second)
let consumer2 = HAPSecureChannel(readKey: keyData, writeKey: keyData)
check("firstInOrderReturnsPlaintext", try consumer2.open(first) == p)
check("secondInOrderReturnsPlaintext", try consumer2.open(second) == p)

// Criterion 3 + counter probe: flipped tag throws, no plaintext, read counter not advanced.
let tamperedProducer = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let validAtZero = try tamperedProducer.seal(p)
var tamperedAtZero = validAtZero
tamperedAtZero[tamperedAtZero.index(before: tamperedAtZero.endIndex)] ^= 1
let consumer3 = HAPSecureChannel(readKey: keyData, writeKey: keyData)
var returnedPlaintext: Data?
var threwOnTamperedTag = false
var authenticationFailure = false
do {
    returnedPlaintext = try consumer3.open(tamperedAtZero)
} catch {
    threwOnTamperedTag = true
    if case CryptoKitError.authenticationFailure = error { authenticationFailure = true }
}
check("flippedTagThrows", threwOnTamperedTag)
check("flippedTagAuthenticationFailure", authenticationFailure)
check("flippedTagReturnsNoPlaintext", returnedPlaintext == nil)
check("flippedTagReadCounterUnchangedAtZero", try consumer3.open(validAtZero) == p)
check("subsequentValidFrameOpensAtZero", try consumer3.open(try tamperedProducer.seal(p)) == p)

// Same probe at read counter 1.
let producerAtOne = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let validFirst = try producerAtOne.seal(p)
let validSecond = try producerAtOne.seal(p)
let consumerAtOne = HAPSecureChannel(readKey: keyData, writeKey: keyData)
check("openFirstToAdvanceReadCounter", try consumerAtOne.open(validFirst) == p)
var tamperedAtOne = validSecond
tamperedAtOne[tamperedAtOne.index(before: tamperedAtOne.endIndex)] ^= 1
var threwAtOne = false
do { _ = try consumerAtOne.open(tamperedAtOne); returnedPlaintext = Data() } catch { threwAtOne = true; returnedPlaintext = nil }
check("flippedTagThrowsAtReadCounterOne", threwAtOne)
check("flippedTagReturnsNoPlaintextAtReadCounterOne", returnedPlaintext == nil)
check("flippedTagReadCounterUnchangedAtOne", try consumerAtOne.open(validSecond) == p)

// Invalid frames also do not advance read counter; TASK-046 will type lengths.
let invalidConsumerProducer = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let validForInvalidChecks = try invalidConsumerProducer.seal(p)
let invalidConsumer = HAPSecureChannel(readKey: keyData, writeKey: keyData)
var invalidThrew = false
do { _ = try invalidConsumer.open(Data()) } catch { invalidThrew = true }
check("invalidLengthThrowsWithoutCounterAdvanceSetup", invalidThrew)
check("invalidLengthReadCounterUnchanged", try invalidConsumer.open(validForInvalidChecks) == p)

// Read and write counters are independent.
let independentChannel = HAPSecureChannel(readKey: keyData, writeKey: keyData)
_ = try independentChannel.seal(p)
_ = try independentChannel.seal(p)
_ = try independentChannel.seal(p)
let independentProducer = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let incomingFirst = try independentProducer.seal(p)
let incomingSecond = try independentProducer.seal(p)
check("sealsDoNotAdvanceReadCounter", try independentChannel.open(incomingFirst) == p)
check("sealsDoNotAdvanceReadCounterSecond", try independentChannel.open(incomingSecond) == p)

let independentReads = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let independentReadsProducer = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let readOnlyFirst = try independentReadsProducer.seal(p)
check("openDoesNotAdvanceWriteCounterSetup", try independentReads.open(readOnlyFirst) == p)
let readOnlyOutgoing = try independentReads.seal(p)
let readOnlyReference = try HAPSecureChannel(readKey: keyData, writeKey: keyData).seal(p)
// readOnlyReference uses counter 0; readOnlyOutgoing uses write counter 0 because reads did not touch it.
check("openDoesNotAdvanceWriteCounter", readOnlyOutgoing == readOnlyReference)

// Failed seal leaves write counter unchanged. Plaintext one byte too long for UInt16 frame body.
let failedSealChannel = HAPSecureChannel(readKey: keyData, writeKey: keyData)
let tooLong = Data(repeating: 0, count: Int(UInt16.max) - 16 + 1)
var failedSealThrew = false
do { _ = try failedSealChannel.seal(tooLong); } catch { failedSealThrew = true }
check("overlongSealThrows", failedSealThrew)
let afterFailedSeal = try failedSealChannel.seal(p)
let failedSealReference = try HAPSecureChannel(readKey: keyData, writeKey: keyData).seal(p)
check("failedSealWriteCounterUnchanged", afterFailedSeal == failedSealReference)

// Full 12-byte little-endian counter checks, including byte0/byte1 carry, plus no-AAD independent output.
let carryChannel = HAPSecureChannel(readKey: keyData, writeKey: keyData)
var frames = [Data]()
for _ in 0..<257 { frames.append(try carryChannel.seal(p)) }
let zeroNonce = [UInt8](repeating: 0, count: 12)
var oneByte0 = zeroNonce; oneByte0[0] = 1
var oneByte1 = zeroNonce; oneByte1[1] = 1
var byte0Max = zeroNonce; byte0Max[0] = 255
check("counterStartsAtZero", frames[0] == (try independentlySealedFrame(p, key: key, nonceBytes: zeroNonce)))
check("counterByte0Increments", frames[1] == (try independentlySealedFrame(p, key: key, nonceBytes: oneByte0)))
check("counterByte0Max", frames[255] == (try independentlySealedFrame(p, key: key, nonceBytes: byte0Max)))
check("counterLittleEndianCarry", frames[256] == (try independentlySealedFrame(p, key: key, nonceBytes: oneByte1)))
check("noAADOutputMatchesIndependentCryptoKit", frames[0] == (try independentlySealedFrame(p, key: key, nonceBytes: zeroNonce)))

// HAP accessory key direction: open inbound controller→accessory with writeKey; seal outbound accessory→controller with readKey.
let readKeyData = Data(repeating: 1, count: 32)
let writeKeyData = Data(repeating: 2, count: 32)
let readKey = SymmetricKey(data: readKeyData)
let writeKey = SymmetricKey(data: writeKeyData)
let directionChannel = HAPSecureChannel(readKey: readKeyData, writeKey: writeKeyData)
let outboundExpected = try independentlySealedFrame(p, key: readKey, nonceBytes: zeroNonce)
let outbound = try directionChannel.seal(p)
check("sealUsesReadKey", outbound == outboundExpected)

let inboundChannel = HAPSecureChannel(readKey: readKeyData, writeKey: writeKeyData)
let inbound = try independentlySealedFrame(p, key: writeKey, nonceBytes: zeroNonce)
check("openUsesWriteKey", try inboundChannel.open(inbound) == p)

print("FAILED_CHECK_COUNT=\(failed)")
print(failed == 0 ? "ALL_CHECKS_PASSED" : "CHECKS_FAILED")
exit(failed == 0 ? 0 : 1)
