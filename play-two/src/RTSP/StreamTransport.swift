import Foundation

/// Ports extracted from an RTSP SETUP request's `Transport` header.
///
/// Narrow model for FEAT-006: only the UDP ports the receivers need to bind.
/// `serverPort` is optional because not every SETUP transports it.
struct StreamTransport: Equatable {
    /// Audio (client) RTP port.
    let clientPort: UInt16

    /// RTCP/control port.
    let controlPort: UInt16

    /// Timing (NTP) port.
    let timingPort: UInt16

    /// Optional server-side port, when the SETUP transports one.
    let serverPort: UInt16?

    /// Parses the `Transport` header of an RTSP SETUP request.
    ///
    /// The header is a semicolon-separated list (e.g.
    /// `RTP/AVP/UDP;unicast;client_port=5000;control_port=5001;timing_port=5002`).
    /// `client_port`, `control_port` and `timing_port` are all required;
    /// `server_port` is optional. A missing required field, a non-numeric
    /// value, or an out-of-range value makes the whole parse fail (`nil`),
    /// with no partial model.
    static func parse(from request: RTSPRequest) -> StreamTransport? {
        guard let transport = request.header("Transport") else { return nil }

        var clientPort: UInt16?
        var controlPort: UInt16?
        var timingPort: UInt16?
        var serverPort: UInt16?

        for field in transport.split(separator: ";") {
            let token = field.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else { continue }

            // Non-keyed tokens (e.g. `RTP/AVP/UDP`, `unicast`) carry no port.
            guard let equals = token.firstIndex(of: "=") else { continue }

            let key = token[..<equals]
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            let value = token[token.index(after: equals)...]
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let isPortField = (key == "client_port" || key == "control_port"
                || key == "timing_port" || key == "server_port")

            guard let port = UInt16(value) else {
                // A port field with a non-numeric value fails the whole parse.
                if isPortField { return nil }
                continue
            }

            switch key {
            case "client_port": clientPort = port
            case "control_port": controlPort = port
            case "timing_port": timingPort = port
            case "server_port": serverPort = port
            default: break
            }
        }

        guard let client = clientPort,
              let control = controlPort,
              let timing = timingPort else {
            return nil
        }

        return StreamTransport(clientPort: client,
                               controlPort: control,
                               timingPort: timing,
                               serverPort: serverPort)
    }
}
