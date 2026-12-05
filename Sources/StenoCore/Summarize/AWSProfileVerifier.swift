import Foundation

/// Checks that an AWS profile signs in: resolves its credentials with
/// `AWSCredentialResolver` (static keys or a `credential_process`), then makes
/// one SigV4-signed STS `GetCallerIdentity` call. The transport and the
/// credential source are injected so tests need no network or real profile.
///
/// `verify` is nonisolated and async, so a caller on the main actor waits
/// without blocking it while a `credential_process` runs.
struct AWSProfileVerifier: Sendable {
    /// Why a profile did not verify, short enough for one Settings row. Never
    /// carries a secret: credential errors already drop helper output, and STS
    /// error codes name the problem, not the key.
    struct Failure: Error, Equatable, Sendable {
        let reason: String
    }

    let transport: any HTTPTransport
    let credentials: @Sendable (String) -> any AWSCredentialProviding
    /// How long the STS call may take. Credential resolution has its own bound
    /// (`SubprocessRunner.defaultTimeout`).
    let timeout: Duration

    init(
        transport: any HTTPTransport,
        credentials: @escaping @Sendable (String) -> any AWSCredentialProviding,
        timeout: Duration = .seconds(15)
    ) {
        self.transport = transport
        self.credentials = credentials
        self.timeout = timeout
    }

    /// Production wiring: the AWS CLI's credential chain and URLSession.
    static let live = AWSProfileVerifier(
        transport: URLSessionTransport(session: URLSession(configuration: .ephemeral)),
        credentials: { AWSCredentialResolver(profile: $0) }
    )

    /// Verify `profile` against STS in `region`. Success carries the account id.
    func verify(profile: String, region: String) async -> Result<String, Failure> {
        let creds: AWSCredentials
        do {
            creds = try await credentials(profile).resolve()
        } catch let error as SummarizationError {
            if case .notConfigured = error { return .failure(Failure(reason: "No credentials for this profile")) }
            return .failure(Failure(reason: Self.message(error)))
        } catch {
            return .failure(Failure(reason: error.localizedDescription))
        }

        let request = Self.request(region: region, credentials: creds, date: Date())
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await send(request)
        } catch let error as URLError where error.code == .timedOut {
            return .failure(Failure(reason: "AWS did not answer in time"))
        } catch {
            return .failure(Failure(reason: "Could not reach AWS: \(error.localizedDescription)"))
        }
        guard (200..<300).contains(response.statusCode) else {
            let code = Self.xmlValue("Code", in: data).map { " (\($0))" } ?? ""
            return .failure(Failure(reason: "AWS rejected the credentials\(code)"))
        }
        guard let account = Self.xmlValue("Account", in: data) else {
            return .failure(Failure(reason: "Unexpected answer from AWS"))
        }
        return .success(account)
    }

    /// The signed `GetCallerIdentity` request for `region`.
    static func request(region: String, credentials: AWSCredentials, date: Date) -> URLRequest {
        let url = URL(string: "https://sts.\(region).amazonaws.com/")!
        let body = Data("Action=GetCallerIdentity&Version=2011-06-15".utf8)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        let signed = AWSSigV4.sign(
            method: "POST",
            url: url,
            region: region,
            service: "sts",
            payload: body,
            credentials: credentials,
            date: date
        )
        for (name, value) in signed {
            request.setValue(value, forHTTPHeaderField: name)
        }
        return request
    }

    /// Send with the deadline: whichever of the call and the timer finishes
    /// first wins, and the other is cancelled.
    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await withThrowingTaskGroup(of: (Data, HTTPURLResponse)?.self) { group in
            group.addTask { [transport] in try await transport.send(request) }
            group.addTask { [timeout] in
                try await Task.sleep(for: timeout)
                return nil
            }
            defer { group.cancelAll() }
            guard let first = try await group.next(), let result = first else {
                throw URLError(.timedOut)
            }
            return result
        }
    }

    /// The text of the first `<name>` element in an STS XML answer.
    static func xmlValue(_ name: String, in data: Data) -> String? {
        guard let text = String(data: data, encoding: .utf8),
              let open = text.range(of: "<\(name)>"),
              let close = text.range(of: "</\(name)>", range: open.upperBound..<text.endIndex) else {
            return nil
        }
        let value = text[open.upperBound..<close.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private static func message(_ error: SummarizationError) -> String {
        switch error {
        case .notConfigured(let m), .noAccess(let m), .network(let m), .decode(let m): m
        }
    }
}
