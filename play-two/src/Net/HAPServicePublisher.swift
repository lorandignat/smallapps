import Foundation

/// The `_hap._tcp` Bonjour advertisement, published beside `_airplay._tcp` on
/// the receiver's existing listener port (TASK-048, FEAT-012).
///
/// `NWListener.Service` advertises one type, so the HAP registration is a
/// DNS-SD advertisement only: it opens no second socket and shares the
/// `_airplay._tcp` listener's port. This protocol is injected so tests use a
/// spy and no run loop is needed.
protocol HAPServicePublisher: AnyObject {

    /// Registers a service of `type` named `name` on `port`, advertising
    /// `txtRecord`. Replaces any registration this publisher holds.
    ///
    /// - Parameters:
    ///   - type: the Bonjour service type; `_hap._tcp` for HAP.
    ///   - name: the advertised instance name; the same name `_airplay._tcp`
    ///     uses.
    ///   - port: the existing listener's port.
    ///   - txtRecord: the HAP TXT dictionary (`HAPTXTRecord.dictionary`).
    func publish(type: String, name: String, port: UInt16, txtRecord: [String: String])

    /// Withdraws the registration. Safe when nothing is published.
    func withdraw()
}

/// Foundation `NetService` conformer for `HAPServicePublisher`.
///
/// `NetService.publish()` advertises the service on the existing port; it does
/// not listen, so no second socket is opened. No run loop is required to
/// construct this object; publishing needs the caller's run loop as any
/// Foundation `NetService` does.
final class FoundationHAPServicePublisher: HAPServicePublisher {

    /// The Bonjour registration domain; empty means all available domains.
    static let domain = ""

    private var service: NetService?

    /// Creates a publisher holding no registration.
    init() {}

    func publish(type: String, name: String, port: UInt16, txtRecord: [String: String]) {
        withdraw()
        let service = Self.makeService(type: type, name: name, port: port, txtRecord: txtRecord)
        self.service = service
        service.publish()
    }

    func withdraw() {
        service?.stop()
        service = nil
    }

    /// Builds the `NetService` a `publish` call would register, with the TXT
    /// record encoded, without publishing it. Internal for tests.
    static func makeService(
        type: String,
        name: String,
        port: UInt16,
        txtRecord: [String: String]
    ) -> NetService {
        let service = NetService(
            domain: domain,
            type: type,
            name: name,
            port: Int32(port)
        )
        _ = service.setTXTRecord(Self.txtRecordData(for: txtRecord))
        return service
    }

    /// The Bonjour TXT record form: every value UTF-8 encoded, keys unchanged.
    static func txtRecordData(for txtRecord: [String: String]) -> Data {
        let values = txtRecord.mapValues { Data($0.utf8) }
        return NetService.data(fromTXTRecord: values)
    }
}
