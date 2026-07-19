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
struct URLSessionTransport: HTTPTransport {
    let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SummarizationError.network("Response was not an HTTP response")
        }
        return (data, http)
    }
}
