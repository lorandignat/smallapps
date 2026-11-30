import Foundation

/// Swift lifecycle wrapper for the vendored FairPlay C API.
final class PlayFairSession {
    enum Error: Swift.Error, Equatable {
        case initializationFailed
        case invalidRequestLength(expected: Int, actual: Int)
        case unsupportedVersion
        case invalidSetupMode
        case setupRequired
        case handshakeRequired
        case operationFailed
    }

    private let handle: OpaquePointer
    private var hasSetup = false
    private var hasHandshake = false

    init() throws {
        guard let handle = fairplay_init(nil) else {
            throw Error.initializationFailed
        }
        self.handle = handle
    }

    deinit {
        fairplay_destroy(handle)
    }

    func setup(request: Data) throws -> Data {
        guard request.count == 16 else {
            throw Error.invalidRequestLength(expected: 16, actual: request.count)
        }
        guard request[4] == 0x03 else {
            throw Error.unsupportedVersion
        }
        guard request[14] < 4 else {
            throw Error.invalidSetupMode
        }

        hasSetup = false
        hasHandshake = false
        var response = Data(count: 142)
        let status = request.withUnsafeBytes { requestBytes -> Int32? in
            guard let requestBase = requestBytes.baseAddress else { return nil }
            return response.withUnsafeMutableBytes { responseBytes -> Int32? in
                guard let responseBase = responseBytes.baseAddress else { return nil }
                return fairplay_setup(
                    handle,
                    requestBase.assumingMemoryBound(to: UInt8.self),
                    responseBase.assumingMemoryBound(to: UInt8.self)
                )
            }
        }

        guard let status, status == 0 else {
            throw Error.operationFailed
        }
        hasSetup = true
        return response
    }

    func handshake(request: Data) throws -> Data {
        guard hasSetup else {
            throw Error.setupRequired
        }
        guard request.count == 164 else {
            throw Error.invalidRequestLength(expected: 164, actual: request.count)
        }
        guard request[4] == 0x03 else {
            throw Error.unsupportedVersion
        }

        hasHandshake = false
        var response = Data(count: 32)
        let status = request.withUnsafeBytes { requestBytes -> Int32? in
            guard let requestBase = requestBytes.baseAddress else { return nil }
            return response.withUnsafeMutableBytes { responseBytes -> Int32? in
                guard let responseBase = responseBytes.baseAddress else { return nil }
                return fairplay_handshake(
                    handle,
                    requestBase.assumingMemoryBound(to: UInt8.self),
                    responseBase.assumingMemoryBound(to: UInt8.self)
                )
            }
        }

        guard let status, status == 0 else {
            hasHandshake = false
            throw Error.operationFailed
        }
        hasHandshake = true
        return response
    }

    func decrypt(input: Data) throws -> Data {
        guard input.count == 72 else {
            throw Error.invalidRequestLength(expected: 72, actual: input.count)
        }
        guard hasHandshake else {
            throw Error.handshakeRequired
        }

        var output = Data(count: 16)
        let status = input.withUnsafeBytes { inputBytes -> Int32? in
            guard let inputBase = inputBytes.baseAddress else { return nil }
            return output.withUnsafeMutableBytes { outputBytes -> Int32? in
                guard let outputBase = outputBytes.baseAddress else { return nil }
                return fairplay_decrypt(
                    handle,
                    inputBase.assumingMemoryBound(to: UInt8.self),
                    outputBase.assumingMemoryBound(to: UInt8.self)
                )
            }
        }

        guard let status, status == 0 else {
            throw Error.operationFailed
        }
        return output
    }
}
