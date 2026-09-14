import Foundation

/// A narrow seam over HTTP so providers can be unit tested without the network.
///
/// The production implementation is URLSession; tests inject a fake that returns
/// canned data and a status code. Keeping the boundary this thin means request
/// building and response decoding stay pure and testable, while the untestable
/// network call is the only thing behind the seam.
protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// URLSession-backed transport used in production.
///
/// The default session allows an hour per request. URLSession's own default is
/// 60 seconds, which fails a healthy long inference: a large transcript can
/// take Claude on Bedrock many minutes, and AWS recommends a client read
/// timeout of at least 3600 seconds for it. The resource timeout is the same
/// bound so a dead connection cannot sit open past it.
struct URLSessionTransport: HTTPTransport {
    /// Seconds a single provider request may take before the transport fails it.
    static let requestTimeout: TimeInterval = 3600

    let session: URLSession

    init(session: URLSession = URLSessionTransport.makeSession()) {
        self.session = session
    }

    /// An ephemeral session configured with the long inference timeout.
    static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = requestTimeout
        config.timeoutIntervalForResource = requestTimeout
        return URLSession(configuration: config)
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SummarizationError.network("Response was not an HTTP response")
        }
        return (data, http)
    }
}
