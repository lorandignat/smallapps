import Foundation

/// Builds RTSP/1.0 responses.
///
/// Pure value type: request in, bytes out. No socket, no I/O. Later tasks route
/// live requests through this builder.
struct RTSPResponse {
    /// Builds a response with an optional binary body.
    ///
    /// `headers` carries extra response header fields; `CSeq` and
    /// `Content-Length` are always rendered. Optional `headers` defaults to
    /// none, preserving existing callers.
    static func response(
        for request: RTSPRequest,
        status: Int,
        reason: String,
        body: Data = Data(),
        headers: [String: String] = [:]
    ) -> Data {
        let cseq = request.header("CSeq") ?? "0"
        var head = "RTSP/1.0 \(status) \(reason)\r\n"
            + "CSeq: \(cseq)\r\n"
            + "Content-Length: \(body.count)\r\n"
        for name in headers.keys.sorted() {
            head += "\(name): \(headers[name] ?? "")\r\n"
        }
        head += "\r\n"
        var response = Data(head.utf8)
        response.append(body)
        return response
    }

    /// Minimal OPTIONS response for an RTSP request.
    ///
    /// Echoes the request CSeq and advertises the RTSP methods supported by the
    /// RAOP/AirPlay session shape we implement incrementally.
    static func options(for request: RTSPRequest) -> Data {
        let cseq = request.header("CSeq") ?? "0"
        // Public methods pinned to the Unofficial AirPlay Protocol Specification
        // (nto.github.io/AirPlay.html, section 5.1 "OPTIONS"), which records the
        // RTSP OPTIONS response Public header as:
        // ANNOUNCE, SETUP, RECORD, PAUSE, FLUSH, TEARDOWN, OPTIONS, GET_PARAMETER,
        // SET_PARAMETER, POST, GET.
        // If device evidence requires a different value, re-cut TASK-023 rather
        // than silently changing this fixture.
        let response = "RTSP/1.0 200 OK\r\n"
            + "CSeq: \(cseq)\r\n"
            + "Public: ANNOUNCE, SETUP, RECORD, PAUSE, FLUSH, TEARDOWN, OPTIONS, GET_PARAMETER, SET_PARAMETER, POST, GET\r\n"
            + "\r\n"
        return Data(response.utf8)
    }
}
