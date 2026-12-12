import Network
import XCTest
@testable import PlayTwo

/// NTP timing responder (TASK-059, RFC 5905 subset).
///
/// All fixtures are synthetic 48-byte requests built in-test; the clock is
/// injected, so timestamps are exact and no real time is involved. Sockets are
/// bound with `.any` (ephemeral), never a fixed port. If the simulator refuses
/// to bind, the pure response-builder tests still cover criteria 1-2 and only
/// the socket half of the round-trip test did not run.
final class NTPResponderTests: XCTestCase {

    /// 2001-09-09T01:46:40.5Z: 3_208_988_800.5 s after the NTP epoch, i.e.
    /// seconds `0xBF454880`, fraction `0x80000000`.
    private let fixedDate = Date(timeIntervalSince1970: 1_000_000_000.5)
    private let expectedWord: [UInt8] = [0xBF, 0x45, 0x48, 0x80, 0x80, 0x00, 0x00, 0x00]
    private let queue = DispatchQueue(label: "com.lorand.playtwo.ntp-responder-tests")

    // MARK: - Criterion 1: 48-byte request in, 48-byte server reply out

    func testResponseForA48ByteRequestIsAServerReplyEchoingTheOrigin() throws {
        let origin: [UInt8] = [0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88]
        let reply = try XCTUnwrap(
            NTPResponder.response(for: request(origin: origin), clock: { self.fixedDate })
        )

        XCTAssertEqual(reply.count, 48)
        XCTAssertEqual(reply[0], 0x24, "LI 0, VN 4, mode 4 (server)")
        XCTAssertEqual(
            Array(reply[24..<32]),
            origin,
            "origin timestamp echoes the request's transmit timestamp (request bytes 40..47)"
        )
        XCTAssertEqual(Array(reply[32..<40]), expectedWord, "receive timestamp comes from the clock")
        XCTAssertEqual(Array(reply[40..<48]), expectedWord, "transmit timestamp comes from the clock")
    }

    // MARK: - Criterion 2: datagrams shorter than 48 bytes are ignored

    func testShortDatagramProducesNoResponse() {
        for length in [0, 1, 20, 47] {
            XCTAssertNil(
                NTPResponder.response(for: Data(repeating: 0, count: length), clock: { self.fixedDate }),
                "a \(length)-byte datagram must be ignored"
            )
        }

        // 48 bytes is the minimum, not the maximum: an NTP extension is still
        // answered from its first 48 bytes.
        var extended = request(origin: [UInt8](repeating: 0x42, count: 8))
        extended.append(contentsOf: [UInt8](repeating: 0xAA, count: 16))
        XCTAssertNotNil(NTPResponder.response(for: extended, clock: { self.fixedDate }))
    }

    // MARK: - Timestamp format

    func testTimestampUsesTheNTPEpochAndFixedPoint() {
        let (seconds, fraction) = NTPResponder.timestamp(for: fixedDate)
        XCTAssertEqual(seconds, 0xBF45_4880)
        XCTAssertEqual(fraction, 0x8000_0000)

        // The Unix epoch is exactly 2_208_988_800 s after the NTP epoch.
        let unix = NTPResponder.timestamp(for: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(unix.seconds, 2_208_988_800)
        XCTAssertEqual(unix.fraction, 0)
    }

    // MARK: - Criteria 1-2 over UDP on an ephemeral port

    func testAnswersAValidRequestAndIgnoresAShortDatagramOnTheBoundPort() throws {
        let responder = NTPResponder(port: .any, clock: { self.fixedDate })
        let settled = expectation(description: "responder reports listening or failed")
        var settledOnce = false
        responder.onStateChange = { state in
            switch state {
            case .listening, .failed:
                if !settledOnce {
                    settledOnce = true
                    settled.fulfill()
                }
            default:
                break
            }
        }
        responder.start()
        wait(for: [settled], timeout: 5)
        defer { responder.stop() }

        guard case .listening = responder.state, let boundPort = responder.boundPort else {
            // Binding is unavailable in this simulator run; the pure builder
            // tests above still cover criteria 1-2. Same policy as
            // `RTPReceiver`'s ephemeral-port test.
            return
        }

        let origin: [UInt8] = [0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11]
        let reply = try XCTUnwrap(
            exchange(request(origin: origin), to: boundPort),
            "a 48-byte request on the bound port must be answered"
        )
        XCTAssertEqual(reply.count, 48)
        XCTAssertEqual(reply[0], 0x24)
        XCTAssertEqual(Array(reply[24..<32]), origin)
        XCTAssertEqual(Array(reply[32..<40]), expectedWord)
        XCTAssertEqual(Array(reply[40..<48]), expectedWord)

        XCTAssertNil(
            exchange(Data(repeating: 0, count: 20), to: boundPort, timeout: 0.5),
            "a 20-byte datagram must get no reply"
        )
        let second = try XCTUnwrap(
            exchange(request(origin: origin), to: boundPort),
            "the responder must keep running after a short datagram"
        )
        XCTAssertEqual(second.count, 48)
    }

    // MARK: - Criterion 3: lifecycle

    func testStartTwiceIsANoOpAndStopTwiceIsSafe() {
        let responder = NTPResponder(port: .any)
        var listeningCount = 0
        var settledOnce = false
        let settled = expectation(description: "listening or failed")
        let cancelled = expectation(description: "cancelled")
        responder.onStateChange = { state in
            switch state {
            case .listening:
                listeningCount += 1
                if !settledOnce {
                    settledOnce = true
                    settled.fulfill()
                }
            case .failed:
                if !settledOnce {
                    settledOnce = true
                    settled.fulfill()
                }
            case .cancelled:
                cancelled.fulfill()
            default:
                break
            }
        }

        responder.start()
        responder.start() // no-op: no second listener
        wait(for: [settled], timeout: 5)

        responder.stop()
        responder.stop() // safe: the socket is already closing
        wait(for: [cancelled], timeout: 5)

        XCTAssertEqual(responder.state, .cancelled)
        XCTAssertLessThanOrEqual(listeningCount, 1, "the second start must not bind a second listener")
    }

    // MARK: - Pipeline wiring

    func testTimingPipelineStartsTheResponderOnTheTimingPortAndStopsIt() {
        let factory = SpyResponderFactory()
        let pipeline = NTPTimingPipeline(timingPort: 7002, responderFactory: factory.make)

        pipeline.start()
        XCTAssertEqual(factory.ports, [7002], "the responder is created for the session's timing port")
        XCTAssertEqual(factory.responder.startCount, 1)

        pipeline.start()
        XCTAssertEqual(factory.ports, [7002], "a repeated start must not create a second responder")
        XCTAssertEqual(factory.responder.startCount, 1)

        pipeline.stop()
        XCTAssertEqual(factory.responder.stopCount, 1)

        pipeline.stop()
        XCTAssertEqual(factory.responder.stopCount, 1, "a repeated stop must not stop twice")
    }

    // MARK: - Helpers

    /// A synthetic NTP client request with `origin` as its transmit timestamp.
    private func request(origin: [UInt8]) -> Data {
        precondition(origin.count == 8)
        var bytes = [UInt8](repeating: 0, count: 48)
        bytes[0] = 0x23 // LI 0, VN 4, mode 3 (client)
        bytes.replaceSubrange(40..<48, with: origin)
        return Data(bytes)
    }

    /// Sends one UDP datagram to `port` and returns the reply, if any. For a
    /// payload shorter than 48 bytes the wait is inverted: a reply fails the
    /// test and `nil` is returned after the timeout.
    private func exchange(_ payload: Data, to port: NWEndpoint.Port, timeout: TimeInterval = 2) -> Data? {
        let ready = expectation(description: "udp client ready")
        let armed = expectation(description: "udp reply")
        if payload.count < 48 {
            armed.isInverted = true
        }
        var reply: Data?
        let connection = NWConnection(host: "127.0.0.1", port: port, using: .udp)
        connection.stateUpdateHandler = { state in
            guard case .ready = state else { return }
            ready.fulfill()
            connection.send(content: payload, completion: .contentProcessed { _ in
                connection.receiveMessage { data, _, _, _ in
                    reply = data
                    armed.fulfill()
                }
            })
        }
        connection.start(queue: queue)
        wait(for: [ready], timeout: timeout)
        wait(for: [armed], timeout: timeout)
        connection.cancel()
        return payload.count < 48 ? nil : reply
    }

    // MARK: - Spies

    private final class SpyResponder: NTPResponding {
        private let lock = NSLock()
        private var starts = 0
        private var stops = 0

        var startCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return starts
        }

        var stopCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return stops
        }

        func start() {
            lock.lock()
            starts += 1
            lock.unlock()
        }

        func stop() {
            lock.lock()
            stops += 1
            lock.unlock()
        }
    }

    private final class SpyResponderFactory {
        let responder = SpyResponder()
        private let lock = NSLock()
        private var createdPorts: [Int] = []

        var ports: [Int] {
            lock.lock()
            defer { lock.unlock() }
            return createdPorts
        }

        func make(_ timingPort: Int) -> NTPResponding {
            lock.lock()
            createdPorts.append(timingPort)
            lock.unlock()
            return responder
        }
    }
}
