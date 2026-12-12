import Foundation
import XCTest
@testable import PlayTwo

/// Pipeline lifecycle driven through the router's request handlers without a
/// socket (TASK-058).
///
/// A spy pipeline/factory is injected, so no RTP socket is opened and no
/// `AVAudioEngine` is created. `responsePayload` runs the same `SETUP`/`RECORD`/
/// `TEARDOWN` handling as a live connection.
final class RTSPStreamPipelineTests: XCTestCase {

    // MARK: - Criterion 1

    func testSetupThenRecordStartsPipelineOnceWithKeyAndPorts() throws {
        let factory = SpyFactory()
        let router = makeRouter(factory: factory)
        let state = router.makeConnectionState()

        XCTAssertEqual(try status(router, state, method: "SETUP", body: try setupBody()), 200)
        XCTAssertEqual(factory.createCount, 1, "a successful SETUP must create one pipeline")
        XCTAssertEqual(
            factory.createdKeys.first,
            try PayloadKey(bytes: Data(repeating: 0x5A, count: 32)),
            "the pipeline must receive the SETUP payload key"
        )
        XCTAssertEqual(factory.createdPorts.first?.0, 7000)
        XCTAssertEqual(factory.createdPorts.first?.1, 7001)
        XCTAssertEqual(factory.createdPorts.first?.2, 7002)
        XCTAssertEqual(factory.pipeline.startCount, 0, "SETUP alone must not start the pipeline")

        XCTAssertEqual(try status(router, state, method: "RECORD"), 200)
        XCTAssertEqual(factory.pipeline.startCount, 1, "RECORD must start the pipeline once")
    }

    func testRepeatedRecordStartsPipelineOnlyOnce() throws {
        let factory = SpyFactory()
        let router = makeRouter(factory: factory)
        let state = router.makeConnectionState()

        _ = try status(router, state, method: "SETUP", body: try setupBody())
        XCTAssertEqual(try status(router, state, method: "RECORD"), 200)
        XCTAssertEqual(try status(router, state, method: "RECORD"), 200)

        XCTAssertEqual(factory.pipeline.startCount, 1, "a repeated RECORD must be a no-op")
    }

    // MARK: - Criterion 2

    func testTeardownAfterRecordStopsPipelineOnceAndSecondTeardownAnswers454() throws {
        let factory = SpyFactory()
        let router = makeRouter(factory: factory)
        let state = router.makeConnectionState()

        _ = try status(router, state, method: "SETUP", body: try setupBody())
        _ = try status(router, state, method: "RECORD")

        XCTAssertEqual(try status(router, state, method: "TEARDOWN"), 200)
        XCTAssertEqual(factory.pipeline.stopCount, 1, "TEARDOWN must stop the pipeline once")

        XCTAssertEqual(try status(router, state, method: "TEARDOWN"), 454)
        XCTAssertEqual(factory.pipeline.stopCount, 1, "a second TEARDOWN must not stop the pipeline again")
    }

    func testTeardownWithoutRecordDoesNotStopUnstartedPipeline() throws {
        let factory = SpyFactory()
        let router = makeRouter(factory: factory)
        let state = router.makeConnectionState()

        _ = try status(router, state, method: "SETUP", body: try setupBody())
        XCTAssertEqual(try status(router, state, method: "TEARDOWN"), 200)

        XCTAssertEqual(factory.pipeline.stopCount, 0, "a pipeline that was never started must not be stopped")
    }

    // MARK: - Criterion 3

    func testRecordWithoutSetupAnswers454AndCreatesNoPipeline() throws {
        let factory = SpyFactory()
        let router = makeRouter(factory: factory)
        let state = router.makeConnectionState()

        XCTAssertEqual(try status(router, state, method: "RECORD"), 454)
        XCTAssertEqual(factory.createCount, 0, "RECORD without SETUP must not create a pipeline")
        XCTAssertEqual(factory.pipeline.startCount, 0)
    }

    func testInvalidSetupCreatesNoPipeline() throws {
        let factory = SpyFactory()
        let router = makeRouter(factory: factory)
        let state = router.makeConnectionState()

        XCTAssertEqual(
            try status(router, state, method: "SETUP", body: Data("not a plist".utf8)),
            400
        )
        XCTAssertEqual(factory.createCount, 0)
    }

    // MARK: - Default factory

    func testDefaultFactoryBuildsAnInertPipeline() throws {
        let pipeline = RTSPStreamPipelineFactoryDefaults.noOp(
            try PayloadKey(bytes: Data(repeating: 0x11, count: 32)),
            6000, 6001, 6002
        )
        pipeline.start()
        pipeline.stop()
    }

    // MARK: - Helpers

    private func makeRouter(factory: SpyFactory) -> RTSPRouter {
        RTSPRouter(
            transportServerPortProvider: { (7000, 7001, 7002) },
            streamPipelineFactory: factory.make
        )
    }

    private func status(
        _ router: RTSPRouter,
        _ state: RTSPRouter.ConnectionState,
        method: String,
        body: Data = Data(),
        cseq: Int = 1
    ) throws -> Int {
        var raw = Data(
            "\(method) rtsp://127.0.0.1/stream RTSP/1.0\r\nCSeq: \(cseq)\r\nContent-Length: \(body.count)\r\n\r\n".utf8
        )
        raw.append(body)
        let request = try XCTUnwrap(RTSPRequest.parse(raw), "test request must parse")
        let response = String(decoding: router.responsePayload(to: request, state: state), as: UTF8.self)
        let statusToken = response.split(separator: " ").dropFirst().first
        return try XCTUnwrap(statusToken.flatMap { Int($0) }, "response must start with a status code: \(response)")
    }

    private func setupBody() throws -> Data {
        try PropertyListSerialization.data(
            fromPropertyList: [
                "streams": [["type": 96, "shk": Data(repeating: 0x5A, count: 32)]],
            ],
            format: .binary,
            options: 0
        )
    }

    // MARK: - Spies

    private final class SpyPipeline: RTSPStreamPipeline {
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

    private final class SpyFactory {
        let pipeline = SpyPipeline()
        private let lock = NSLock()
        private var keys: [PayloadKey] = []
        private var ports: [(Int, Int, Int)] = []

        var createdKeys: [PayloadKey] {
            lock.lock()
            defer { lock.unlock() }
            return keys
        }

        var createdPorts: [(Int, Int, Int)] {
            lock.lock()
            defer { lock.unlock() }
            return ports
        }

        var createCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return keys.count
        }

        func make(
            _ payloadKey: PayloadKey,
            _ serverDataPort: Int,
            _ serverControlPort: Int,
            _ timingPort: Int
        ) -> RTSPStreamPipeline {
            lock.lock()
            keys.append(payloadKey)
            ports.append((serverDataPort, serverControlPort, timingPort))
            lock.unlock()
            return pipeline
        }
    }
}
