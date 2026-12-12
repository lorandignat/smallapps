import CryptoKit
import Network
import XCTest
@testable import PlayTwo

/// The published service descriptor and the refusal paths (TASK-004, FEAT-001
/// S1a/S1d; TASK-048 `_hap._tcp`).
///
/// Every advertiser here binds an ephemeral port (`.any`), never 7000: macOS
/// ControlCenter owns 7000 on the test host, so a listener on it never becomes
/// ready there and no registration appears (`DEC-011`, `DEC-012`). The
/// registration itself is real mDNSResponder work even so; the real port is
/// device evidence (`DEC-012`). The `_hap._tcp` publisher is injected so no
/// run loop is needed and no second registration escapes the test.
final class ServiceAdvertiserTests: XCTestCase {

    /// A valid device id, written out here rather than taken from the record
    /// under test.
    private static let deviceID = "0A:1B:2C:3D:4E:5F"

    /// Advertisers a test started, stopped in `tearDown` so no registration
    /// outlives its test.
    private var tracked: [ServiceAdvertiser] = []

    override func tearDown() {
        for advertiser in tracked {
            // A refused start made no listener, so there is no socket and no
            // state change to wait for.
            guard advertiser.listener != nil else { continue }
            let stopped = expectation(description: "advertiser reports stopped")
            advertiser.onStateChange = { state in
                if state == .stopped { stopped.fulfill() }
            }
            advertiser.stop()
            wait(for: [stopped], timeout: 5)
        }
        tracked.removeAll()
        super.tearDown()
    }

    // MARK: - Criterion 1

    func testStartPublishesTheAirPlayServiceForAValidDeviceID() {
        // The app passes neither port nor name, so the defaults are the
        // contract and are asserted, not assumed (`DEC-011`).
        let defaults = ServiceAdvertiser(deviceID: Self.deviceID)
        XCTAssertEqual(
            defaults.port.rawValue,
            7000,
            "the service must point at the AirPlay 2 port"
        )
        XCTAssertEqual(defaults.name, "PlayTwo", "the instance name must be the app's name")

        let advertiser = startAdvertising()

        guard let service = advertiser.listener?.service else {
            return XCTFail("the advertiser has no listener service")
        }
        XCTAssertEqual(service.type, "_airplay._tcp", "the Apple TV browses _airplay._tcp")
        XCTAssertEqual(service.name, "PlayTwo", "the instance name must be the app's name")
        XCTAssertEqual(
            service.txtRecordObject?.dictionary ?? [:],
            [
                "deviceid": Self.deviceID,
                "features": "0x3C356BD04A7FCA00",
                "model": "AudioAccessory1,1",
                "srcvers": "366.0",
                "sf": "0",
                "vv": "2",
            ],
            "the registered TXT values are the TASK-002 record plus the TASK-020 `sf` flag"
        )
        XCTAssertEqual(advertiser.state, .advertising)
    }

    // MARK: - Criterion 2

    func testStartReachesAdvertisingWithinTwoSeconds() {
        let advertiser = ServiceAdvertiser(name: "PlayTwo", port: .any, deviceID: Self.deviceID)
        let advertising = expectation(description: "advertiser reports advertising")
        advertiser.onStateChange = { state in
            if state == .advertising { advertising.fulfill() }
        }
        tracked.append(advertiser)
        advertiser.start()

        wait(for: [advertising], timeout: 2)

        XCTAssertEqual(advertiser.state, .advertising)
        XCTAssertNotNil(advertiser.listener, "advertising without a listener is not publishing")
    }

    // MARK: - Criterion 3

    func testLongNameFailsWith63AndPublishesNothing() {
        // 64 UTF-8 bytes: one byte over Bonjour's limit for an instance name.
        assertRefusedForLongName(String(repeating: "a", count: 64))

        // The same 64 bytes written as 32 two-byte characters: the limit is
        // UTF-8 bytes, not characters.
        let multibyte = String(repeating: "é", count: 32)
        XCTAssertEqual(multibyte.utf8.count, 64)
        XCTAssertEqual(multibyte.count, 32)
        assertRefusedForLongName(multibyte)

        // The other input that cannot be published intact: a device id that
        // makes no TXT record (`AirPlayTXTRecord.init?` requires its caller to
        // refuse rather than publish a malformed record).
        let invalid = ServiceAdvertiser(name: "PlayTwo", port: .any, deviceID: "not-a-device-id")
        invalid.start()
        guard case .failed = invalid.state else {
            return XCTFail("expected .failed for an invalid device id, got \(invalid.state)")
        }
        XCTAssertNil(invalid.listener, "nothing may be published for an invalid device id")
    }

    // MARK: - Rework: a denied local-network permission becomes `.failed`

    /// A denied Bonjour registration surfaces as `kDNSServiceErr_PolicyDenied`
    /// (-72008) from a listener that has reached `.waiting`, which
    /// ``ReceiverListener`` forwards as `.failed`. The advertiser must leave
    /// `.advertising` and say why: on a device without the required
    /// `project.yml` declarations the registration is refused silently, and
    /// the simulator never enforces the permission, so this is the only state
    /// a tester can see.
    func testPolicyDeniedRegistrationFailsInsteadOfStayingAdvertising() {
        let advertiser = ServiceAdvertiser(name: "PlayTwo", port: .any, deviceID: Self.deviceID)
        advertiser.listenerChanged(.listening)
        XCTAssertEqual(
            advertiser.state,
            .advertising,
            "precondition: the listener had reached .listening, i.e. .advertising"
        )

        advertiser.listenerChanged(.failed(.dns(-72008)))

        guard case .failed(let message) = advertiser.state else {
            return XCTFail(
                "a policy-denied registration must report .failed, got \(advertiser.state)"
            )
        }
        XCTAssertTrue(
            message.contains("Local Network"),
            "the message must point at the Local Network permission, got \"\(message)\""
        )
        XCTAssertTrue(
            message.contains("denied"),
            "the message must say the permission was denied, got \"\(message)\""
        )
    }

    // MARK: - TASK-048 `_hap._tcp`

    /// Criterion 1: `start()` registers exactly one `_hap._tcp` service on
    /// the listener's port, under the advertised name, carrying the
    /// `HAPTXTRecord` dictionary.
    func testStartPublishesOneHAPServiceWithListenerPortNameAndHAPTXTDictionary() throws {
        let spy = HAPServicePublisherSpy()
        let advertisedName = "PlayTwo"
        let listenerPort = try XCTUnwrap(NWEndpoint.Port(rawValue: 5000))
        let advertiser = ServiceAdvertiser(
            name: advertisedName,
            port: listenerPort,
            deviceID: Self.deviceID,
            hapPublisher: spy
        )
        tracked.append(advertiser)

        advertiser.start()

        XCTAssertEqual(spy.registrations.count, 1, "exactly one `_hap._tcp` registration")
        let registration = try XCTUnwrap(spy.registrations.first)
        XCTAssertEqual(registration.type, "_hap._tcp")
        XCTAssertEqual(registration.name, advertisedName, "the advertised name")
        XCTAssertEqual(registration.port, listenerPort.rawValue, "the listener's port")
        let expectedRecord = try XCTUnwrap(
            HAPTXTRecord(
                deviceID: Self.deviceID,
                paired: HAPPairingStore.shared.paired
            )
        )
        XCTAssertEqual(registration.txtRecord, expectedRecord.dictionary, "the HAP TXT dictionary")
        XCTAssertEqual(
            spy.registrations.filter { $0.type == "_hap._tcp" }.count,
            1,
            "no duplicate `_hap._tcp` registration"
        )

        // The existing `_airplay._tcp` registration is untouched, on the same
        // listener and port; no second `NWListener`.
        XCTAssertEqual(advertiser.listener?.service?.type, ServiceAdvertiser.serviceType)
        XCTAssertEqual(advertiser.listener?.service?.name, advertisedName)
        XCTAssertEqual(advertiser.port, listenerPort)
    }

    /// Criterion 2: `stop()` withdraws `_hap._tcp`; `_airplay._tcp` still
    /// reports `.stopped`.
    func testStopWithdrawsHAPServiceAndAirPlayStillReportsStopped() {
        let spy = HAPServicePublisherSpy()
        let advertiser = ServiceAdvertiser(
            name: "PlayTwo",
            port: .any,
            deviceID: Self.deviceID,
            hapPublisher: spy
        )
        let advertising = expectation(description: "advertiser reports advertising")
        advertiser.onStateChange = { state in
            if state == .advertising { advertising.fulfill() }
        }
        tracked.append(advertiser)
        advertiser.start()
        wait(for: [advertising], timeout: 5)

        XCTAssertEqual(spy.registrations.count, 1, "precondition: `_hap._tcp` registered")
        XCTAssertEqual(advertiser.listener?.service?.type, ServiceAdvertiser.serviceType)

        let stopped = expectation(description: "advertiser reports stopped")
        advertiser.onStateChange = { state in
            if state == .stopped { stopped.fulfill() }
        }
        advertiser.stop()
        wait(for: [stopped], timeout: 5)

        XCTAssertEqual(spy.withdrawnCount, 1, "the HAP registration is withdrawn")
        XCTAssertEqual(advertiser.state, .stopped, "`_airplay._tcp` lifecycle reports `.stopped`")
    }

    /// Criterion 3: `project.yml` declares `_hap._tcp`, adds no packages.
    func testProjectDeclaresHAPBonjourServiceAndNoPackages() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let projectRoot = testFile.deletingLastPathComponent().deletingLastPathComponent()
        let projectYML = projectRoot.appendingPathComponent("project.yml")
        let contents = try String(contentsOf: projectYML, encoding: .utf8)

        XCTAssertTrue(contents.contains("_hap._tcp"), "NSBonjourServices must list `_hap._tcp`")
        XCTAssertTrue(contents.contains("_airplay._tcp"), "`_airplay._tcp` stays listed")
        XCTAssertFalse(contents.contains("packages:"), "no package may be added")
    }

    // MARK: - TASK-060 shared pairing server, router and pipeline factory

    /// Criterion 1: `start()` retains one `HAPServer` and the router consults
    /// that same instance, so a `controlKeys` armed by pairing is seen by RTSP.
    func testStartSharesOnePairingServerBetweenAdvertiserAndRouter() {
        let advertiser = startAdvertising()

        XCTAssertNotNil(advertiser.pairingServer, "start() must retain the pairing server")
        XCTAssertTrue(
            advertiser.router?.server === advertiser.pairingServer,
            "the router must consult the same HAPServer instance that arms controlKeys"
        )
    }

    /// Criterion 2 (factory half): the router installed by `start()` builds the
    /// production pipeline; constructing one opens no socket.
    func testStartInstallsTheProductionPipelineFactory() throws {
        let advertiser = startAdvertising()
        let factory = try XCTUnwrap(advertiser.router?.streamPipelineFactory)
        let pipeline = factory(
            try PayloadKey(bytes: Data(repeating: 0x11, count: PayloadKey.keyLength)),
            6000, 6001, 6002
        )

        XCTAssertTrue(pipeline is ProductionRTSPStreamPipeline)
        pipeline.stop() // safe and socket-free before start()
    }

    /// Criterion 2 (spy half): the injected factory records the session's
    /// `PayloadKey` and `(data, control, timing)` ports, and `RECORD` starts the
    /// pipeline it returned. Driven through `responsePayload`, so no RTSP
    /// socket is opened.
    func testSpyFactoryRecordsTheSessionPayloadKeyAndPortsOnRecord() throws {
        let spy = StreamPipelineFactorySpy()
        let advertiser = startAdvertising(streamPipelineFactory: spy.make)
        let router = try XCTUnwrap(advertiser.router)
        XCTAssertNotNil(router.streamPipelineFactory)

        let state = router.makeConnectionState()
        let keyBytes = Data(repeating: 0x5A, count: PayloadKey.keyLength)
        let body = try PropertyListSerialization.data(
            fromPropertyList: ["streams": [["type": 96, "shk": keyBytes]]],
            format: .binary,
            options: 0
        )
        XCTAssertEqual(try status(router, state, method: "SETUP", body: body), 200)
        XCTAssertEqual(try status(router, state, method: "RECORD"), 200)

        XCTAssertEqual(spy.keys, [try PayloadKey(bytes: keyBytes)])
        XCTAssertEqual(spy.ports.map { [$0.0, $0.1, $0.2] }, [[6000, 6001, 6002]])
        XCTAssertEqual(spy.pipeline.startCount, 1, "RECORD must start the created pipeline")
    }

    /// Criterion 3: `stop()` drops the router and the pairing server.
    func testStopClearsRouterAndPairingServer() {
        let advertiser = startAdvertising()
        XCTAssertNotNil(advertiser.router)
        XCTAssertNotNil(advertiser.pairingServer)

        let stopped = expectation(description: "advertiser reports stopped")
        advertiser.onStateChange = { state in
            if state == .stopped { stopped.fulfill() }
        }
        advertiser.stop()

        XCTAssertNil(advertiser.router, "stop() must drop the router")
        XCTAssertNil(advertiser.pairingServer, "stop() must drop the pairing server")
        wait(for: [stopped], timeout: 5)
    }

    /// The decryptor bridge: the coordinator's seam is packet-shaped while the
    /// decryptor takes a serialized datagram. The rebuilt datagram is
    /// byte-identical and decrypts to the original plaintext.
    func testProductionPipelineRebuildsTheDatagramBeforeDecrypting() throws {
        let keyBytes = Data((0..<PayloadKey.keyLength).map { UInt8($0) })
        let key = try PayloadKey(bytes: keyBytes)
        let plaintext = Data("ALAC frame".utf8)
        let sequence: UInt16 = 0x1234
        let header: [UInt8] = [
            0x80,                                   // V=2, P=0, X=0, CC=0
            96,                                     // marker 0, payload type 96
            UInt8(sequence >> 8), UInt8(sequence & 0xFF),
            0x01, 0x02, 0x03, 0x04,                 // timestamp
            0x11, 0x22, 0x33, 0x44,                 // SSRC
        ]
        let nonceBytes = RTPPayloadDecryptor.nonce(forSequenceNumber: sequence)
        let sealed = try ChaChaPoly.seal(
            plaintext,
            using: SymmetricKey(data: keyBytes),
            nonce: try ChaChaPoly.Nonce(data: Data(nonceBytes)),
            authenticating: Data(header[4..<12])
        )
        var datagram = Data(header)
        datagram.append(sealed.ciphertext)
        datagram.append(sealed.tag)
        datagram.append(Data(nonceBytes[4..<12]))

        let packet = try XCTUnwrap(RTPPacket.parse(datagram))
        XCTAssertEqual(
            ProductionRTSPStreamPipeline.datagram(for: packet),
            datagram,
            "the rebuilt datagram must be byte-identical to the one received"
        )
        XCTAssertEqual(
            try ProductionRTSPStreamPipeline.decrypt(packet, payloadKey: key),
            plaintext
        )
    }

    // MARK: - Helpers

    /// Starts an advertiser on an ephemeral port and waits until it reports
    /// `.advertising`.
    private func startAdvertising(
        timeout: TimeInterval = 5,
        streamPipelineFactory: @escaping RTSPStreamPipelineFactory = RTSPStreamPipelineFactoryDefaults.live
    ) -> ServiceAdvertiser {
        let advertiser = ServiceAdvertiser(
            name: "PlayTwo",
            port: .any,
            deviceID: Self.deviceID,
            streamPipelineFactory: streamPipelineFactory
        )
        let advertising = expectation(description: "advertiser reports advertising")
        advertiser.onStateChange = { state in
            if state == .advertising { advertising.fulfill() }
        }
        tracked.append(advertiser)
        advertiser.start()
        wait(for: [advertising], timeout: timeout)
        return advertiser
    }

    /// Sends one request through the router's socket-free handler and returns
    /// the response status code.
    private func status(
        _ router: RTSPRouter,
        _ state: RTSPRouter.ConnectionState,
        method: String,
        body: Data = Data()
    ) throws -> Int {
        var raw = Data(
            "\(method) rtsp://127.0.0.1/stream RTSP/1.0\r\nCSeq: 1\r\nContent-Length: \(body.count)\r\n\r\n".utf8
        )
        raw.append(body)
        let request = try XCTUnwrap(RTSPRequest.parse(raw), "test request must parse")
        let response = String(
            decoding: router.responsePayload(to: request, state: state),
            as: UTF8.self
        )
        let statusToken = response.split(separator: " ").dropFirst().first
        return try XCTUnwrap(
            statusToken.flatMap { Int($0) },
            "response must start with a status code: \(response)"
        )
    }

    /// Starts an advertiser whose `name` is over the limit and asserts the start
    /// was refused, that the message names the 63-byte limit, and that nothing
    /// was published — truncated or otherwise.
    private func assertRefusedForLongName(_ name: String) {
        let advertiser = ServiceAdvertiser(name: name, port: .any, deviceID: Self.deviceID)
        advertiser.start()

        guard case .failed(let message) = advertiser.state else {
            return XCTFail(
                "expected .failed for a \(name.utf8.count)-byte name, got \(advertiser.state)"
            )
        }
        XCTAssertTrue(
            message.contains("63"),
            "the failure must name the 63-byte limit, got \"\(message)\""
        )
        XCTAssertNil(advertiser.listener, "nothing may be published, truncated or otherwise")
    }
}

/// Records `_hap._tcp` registrations; no Bonjour, no run loop.
private final class HAPServicePublisherSpy: HAPServicePublisher {

    /// One recorded registration.
    struct Registration: Equatable {
        let type: String
        let name: String
        let port: UInt16
        let txtRecord: [String: String]
    }

    private(set) var registrations: [Registration] = []
    private(set) var withdrawnCount = 0

    func publish(type: String, name: String, port: UInt16, txtRecord: [String: String]) {
        registrations.append(
            Registration(type: type, name: name, port: port, txtRecord: txtRecord)
        )
    }

    func withdraw() {
        withdrawnCount += 1
    }
}

/// Records the pipeline the router builds and how often it is started; no
/// socket is opened and no audio engine is created.
private final class StreamPipelineFactorySpy {

    /// The one pipeline the factory hands out.
    final class Pipeline: RTSPStreamPipeline {
        private let lock = NSLock()
        private var starts = 0

        var startCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return starts
        }

        func start() {
            lock.lock()
            starts += 1
            lock.unlock()
        }

        func stop() {}
    }

    let pipeline = Pipeline()

    private let lock = NSLock()
    private var storedKeys: [PayloadKey] = []
    private var storedPorts: [(Int, Int, Int)] = []

    var keys: [PayloadKey] {
        lock.lock()
        defer { lock.unlock() }
        return storedKeys
    }

    var ports: [(Int, Int, Int)] {
        lock.lock()
        defer { lock.unlock() }
        return storedPorts
    }

    func make(
        _ payloadKey: PayloadKey,
        _ serverDataPort: Int,
        _ serverControlPort: Int,
        _ timingPort: Int
    ) -> RTSPStreamPipeline {
        lock.lock()
        storedKeys.append(payloadKey)
        storedPorts.append((serverDataPort, serverControlPort, timingPort))
        lock.unlock()
        return pipeline
    }
}
