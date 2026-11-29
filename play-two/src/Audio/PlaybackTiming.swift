import Foundation

struct NTPPacket: Equatable {
    let transmitTimestamp: TimeInterval

    static func parse(_ data: Data) -> NTPPacket? {
        guard data.count >= 48 else { return nil }

        let seconds = readUInt32(data, offset: 40)
        let fraction = readUInt32(data, offset: 44)

        let ntpSeconds = Double(seconds) + Double(fraction) / 4_294_967_296.0
        let unixSeconds = ntpSeconds - 2_208_988_800.0

        return NTPPacket(transmitTimestamp: unixSeconds)
    }

    private static func readUInt32(_ data: Data, offset: Int) -> UInt32 {
        let b0 = UInt32(data[offset])
        let b1 = UInt32(data[offset + 1])
        let b2 = UInt32(data[offset + 2])
        let b3 = UInt32(data[offset + 3])
        return (b0 << 24) | (b1 << 16) | (b2 << 8) | b3
    }
}

struct NTPTiming: Equatable {
    let referenceRTP: Double
    let referenceNTP: TimeInterval
    let clockRate: Double

    init(referenceRTP: some BinaryInteger,
         referenceNTP: TimeInterval,
         clockRate: Double) {
        self.referenceRTP = Double(referenceRTP)
        self.referenceNTP = referenceNTP
        self.clockRate = clockRate
    }

    init(referenceRTP: Double,
         referenceNTP: TimeInterval,
         clockRate: Double) {
        self.referenceRTP = referenceRTP
        self.referenceNTP = referenceNTP
        self.clockRate = clockRate
    }

    init(referenceRTP: some BinaryInteger,
         referenceNTP: TimeInterval,
         rate: Double) {
        self.init(referenceRTP: referenceRTP, referenceNTP: referenceNTP, clockRate: rate)
    }

    init(referenceRTP: Double,
         referenceNTP: TimeInterval,
         rate: Double) {
        self.init(referenceRTP: referenceRTP, referenceNTP: referenceNTP, clockRate: rate)
    }

    init(rtpTimestamp: some BinaryInteger,
         ntpTime: TimeInterval,
         clockRate: Double) {
        self.init(referenceRTP: rtpTimestamp, referenceNTP: ntpTime, clockRate: clockRate)
    }

    init(rtpTimestamp: Double,
         ntpTime: TimeInterval,
         clockRate: Double) {
        self.init(referenceRTP: rtpTimestamp, referenceNTP: ntpTime, clockRate: clockRate)
    }

    init(rtpTimestamp: some BinaryInteger,
         ntpTime: TimeInterval,
         rate: Double) {
        self.init(referenceRTP: rtpTimestamp, referenceNTP: ntpTime, clockRate: rate)
    }

    init(rtpTimestamp: Double,
         ntpTime: TimeInterval,
         rate: Double) {
        self.init(referenceRTP: rtpTimestamp, referenceNTP: ntpTime, clockRate: rate)
    }

    func playbackInstant<T: BinaryInteger>(for rtpTimestamp: T) -> TimeInterval {
        referenceNTP + (Double(rtpTimestamp) - referenceRTP) / clockRate
    }

    func playbackInstant(for rtpTimestamp: Double) -> TimeInterval {
        referenceNTP + (rtpTimestamp - referenceRTP) / clockRate
    }

    static func playbackInstant<T: BinaryInteger>(
        for rtpTimestamp: T,
        referenceRTP: some BinaryInteger,
        referenceNTP: TimeInterval,
        clockRate: Double
    ) -> TimeInterval {
        let timing = NTPTiming(referenceRTP: referenceRTP,
                               referenceNTP: referenceNTP,
                               clockRate: clockRate)
        return timing.playbackInstant(for: rtpTimestamp)
    }

    static func playbackInstant(
        for rtpTimestamp: Double,
        referenceRTP: Double,
        referenceNTP: TimeInterval,
        clockRate: Double
    ) -> TimeInterval {
        let timing = NTPTiming(referenceRTP: referenceRTP,
                               referenceNTP: referenceNTP,
                               clockRate: clockRate)
        return timing.playbackInstant(for: rtpTimestamp)
    }

    static func playbackInstant<T: BinaryInteger>(
        for rtpTimestamp: T,
        referenceRTP: some BinaryInteger,
        referenceNTP: TimeInterval,
        rate: Double
    ) -> TimeInterval {
        playbackInstant(for: rtpTimestamp,
                        referenceRTP: referenceRTP,
                        referenceNTP: referenceNTP,
                        clockRate: rate)
    }
}

typealias PlaybackTiming = NTPTiming
