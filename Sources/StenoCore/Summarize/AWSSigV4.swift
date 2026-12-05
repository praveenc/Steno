import Foundation
import CryptoKit

/// Long-lived or temporary AWS credentials used to sign a request. A session
/// token is present for temporary credentials (STS, isengardcli, SSO) and must
/// then be signed and sent as `x-amz-security-token`.
struct AWSCredentials: Sendable, Equatable {
    let accessKeyId: String
    let secretAccessKey: String
    let sessionToken: String?

    init(accessKeyId: String, secretAccessKey: String, sessionToken: String? = nil) {
        self.accessKeyId = accessKeyId
        self.secretAccessKey = secretAccessKey
        self.sessionToken = sessionToken
    }
}

/// AWS Signature Version 4 signing for HTTP requests.
///
/// Produces the headers that authorize a Bedrock runtime call: `Authorization`,
/// `X-Amz-Date`, `X-Amz-Content-Sha256`, and (for temporary credentials)
/// `X-Amz-Security-Token`. The implementation is deliberately narrow: single
/// chunk payloads and a path made of unreserved characters, which covers the
/// InvokeModel and ListInferenceProfiles endpoints. A query string is signed in
/// canonical form; build it with `canonicalQuery` so the sent URL matches.
/// Verified against the AWS signing-key, get-vanilla, and
/// get-vanilla-query-order-key-case known-answer vectors.
enum AWSSigV4 {
    static let algorithm = "AWS4-HMAC-SHA256"

    /// Sign a request and return the headers to attach. The payload hash always
    /// forms the last line of the canonical request; `includePayloadHashHeader`
    /// only controls whether it is also a signed header (Bedrock and S3 require
    /// it, the plain get-vanilla vector does not).
    static func sign(
        method: String,
        url: URL,
        region: String,
        service: String,
        payload: Data,
        credentials: AWSCredentials,
        date: Date,
        includePayloadHashHeader: Bool = true
    ) -> [String: String] {
        let amzDate = format(date, "yyyyMMdd'T'HHmmss'Z'")
        let dateStamp = format(date, "yyyyMMdd")
        let host = url.host ?? ""
        let payloadHash = sha256Hex(payload)

        var headers: [(name: String, value: String)] = [
            ("host", host),
            ("x-amz-date", amzDate)
        ]
        if includePayloadHashHeader {
            headers.append(("x-amz-content-sha256", payloadHash))
        }
        if let session = credentials.sessionToken {
            headers.append(("x-amz-security-token", session))
        }
        let sorted = headers.sorted { $0.name < $1.name }
        let canonicalHeaders = sorted.map { "\($0.name):\($0.value)\n" }.joined()
        let signedHeaders = sorted.map { $0.name }.joined(separator: ";")

        let canonicalRequest = [
            method,
            canonicalURI(url.path),
            canonicalQuery(of: url),
            canonicalHeaders,
            signedHeaders,
            payloadHash
        ].joined(separator: "\n")

        let scope = "\(dateStamp)/\(region)/\(service)/aws4_request"
        let stringToSign = [
            algorithm,
            amzDate,
            scope,
            sha256Hex(Data(canonicalRequest.utf8))
        ].joined(separator: "\n")

        let key = signingKey(
            secret: credentials.secretAccessKey,
            dateStamp: dateStamp,
            region: region,
            service: service
        )
        let signature = hex(hmac(key: key, data: Data(stringToSign.utf8)))

        let authorization = "\(algorithm) "
            + "Credential=\(credentials.accessKeyId)/\(scope), "
            + "SignedHeaders=\(signedHeaders), "
            + "Signature=\(signature)"

        var result: [String: String] = [
            "Authorization": authorization,
            "X-Amz-Date": amzDate
        ]
        if includePayloadHashHeader {
            result["X-Amz-Content-Sha256"] = payloadHash
        }
        if let session = credentials.sessionToken {
            result["X-Amz-Security-Token"] = session
        }
        return result
    }

    /// Derive the SigV4 signing key. Exposed so a known-answer test can pin the
    /// HMAC chain independently of a full request signature.
    static func signingKey(
        secret: String,
        dateStamp: String,
        region: String,
        service: String
    ) -> Data {
        let kDate = hmac(key: Data(("AWS4" + secret).utf8), data: Data(dateStamp.utf8))
        let kRegion = hmac(key: kDate, data: Data(region.utf8))
        let kService = hmac(key: kRegion, data: Data(service.utf8))
        return hmac(key: kService, data: Data("aws4_request".utf8))
    }

    // MARK: - Canonicalization

    /// Percent-encode each path segment to the unreserved set. Our paths only
    /// contain unreserved characters, so this is a no-op in practice, but it
    /// keeps the canonical URI correct for any input.
    private static func canonicalURI(_ path: String) -> String {
        guard !path.isEmpty else { return "/" }
        let segments = path.split(separator: "/", omittingEmptySubsequences: false)
        return segments.map { encodeSegment(String($0)) }.joined(separator: "/")
    }

    /// The canonical query string for `items`: each name and value
    /// percent-encoded to the unreserved set, sorted by name then value. Use it
    /// as the URL's `percentEncodedQuery` so the sent query is the signed one
    /// (URLComponents leaves `+` unencoded, which a server reads as a space).
    static func canonicalQuery(_ items: [URLQueryItem]) -> String {
        let pairs: [(name: String, value: String)] = items.map {
            (encodeSegment($0.name), encodeSegment($0.value ?? ""))
        }
        return pairs
            .sorted { $0.name == $1.name ? $0.value < $1.value : $0.name < $1.name }
            .map { $0.name + "=" + $0.value }
            .joined(separator: "&")
    }

    private static func canonicalQuery(of url: URL) -> String {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return canonicalQuery(items)
    }

    private static let unreserved: CharacterSet = {
        var set = CharacterSet()
        set.insert(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return set
    }()

    private static func encodeSegment(_ segment: String) -> String {
        segment.addingPercentEncoding(withAllowedCharacters: unreserved) ?? segment
    }

    // MARK: - Primitives

    private static func format(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    private static func sha256Hex(_ data: Data) -> String {
        hex(Data(SHA256.hash(data: data)))
    }

    private static func hmac(key: Data, data: Data) -> Data {
        let code = HMAC<SHA256>.authenticationCode(for: data, using: SymmetricKey(data: key))
        return Data(code)
    }

    private static func hex(_ data: Data) -> String {
        data.map { String(format: "%02x", $0) }.joined()
    }
}
