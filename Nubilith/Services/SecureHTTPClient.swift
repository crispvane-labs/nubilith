import Foundation

/// Converts untrusted floating-point values without the runtime trap `Int(_:)` raises for
/// non-finite or out-of-range input, and validates geographic coordinates.
enum SafeNumber {
    static func roundedInt(_ value: Double) -> Int {
        guard value.isFinite else { return 0 }
        return Int(max(-1_000_000_000, min(1_000_000_000, value.rounded())))
    }

    static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        guard value.isFinite else { return lower }
        return Swift.max(lower, Swift.min(upper, value))
    }

    static func validCoordinates(latitude: Double, longitude: Double) -> Bool {
        latitude.isFinite
            && longitude.isFinite
            && (-90...90).contains(latitude)
            && (-180...180).contains(longitude)
    }
}

enum SecureHTTPError: LocalizedError, Equatable {
    case insecureURL
    case badStatus(Int)
    case responseTooLarge

    var errorDescription: String? {
        switch self {
        case .insecureURL: return "The service address was not a secure HTTPS address"
        case .badStatus(let code): return "HTTP \(code)"
        case .responseTooLarge: return "The response was larger than expected"
        }
    }
}

/// Ephemeral, cookie-free, HTTPS-only (TLS 1.2+) GET client with hard response-size limits
/// and same-host HTTPS redirect enforcement.
final class SecureHTTPClient: NSObject, URLSessionTaskDelegate, Sendable {
    static let shared = SecureHTTPClient()

    static let maxForecastResponseBytes = 2 * 1024 * 1024
    static let maxGeocodingResponseBytes = 500 * 1024

    private let session: URLSession

    override init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 15
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.urlCache = nil
        config.tlsMinimumSupportedProtocolVersion = .TLSv12
        self.session = URLSession(configuration: config)
        super.init()
    }

    func get(_ url: URL, maxBytes: Int = SecureHTTPClient.maxForecastResponseBytes) async throws -> Data {
        guard url.scheme?.lowercased() == "https" else { throw SecureHTTPError.insecureURL }

        let (bytes, response) = try await session.bytes(from: url, delegate: self)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            bytes.task.cancel()
            throw SecureHTTPError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        if response.expectedContentLength > Int64(maxBytes) {
            bytes.task.cancel()
            throw SecureHTTPError.responseTooLarge
        }

        var data = Data()
        for try await byte in bytes {
            guard data.count < maxBytes else {
                bytes.task.cancel()
                throw SecureHTTPError.responseTooLarge
            }
            data.append(byte)
        }
        return data
    }

    /// Follow a redirect only when it stays on HTTPS and on the same host.
    static func isRedirectAllowed(from original: URL?, to target: URL?) -> Bool {
        guard let original, let target else { return false }
        return target.scheme?.lowercased() == "https" && target.host() == original.host()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        Self.isRedirectAllowed(from: task.originalRequest?.url, to: request.url) ? request : nil
    }
}
