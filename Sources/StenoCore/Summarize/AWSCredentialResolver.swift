import Foundation

/// Supplies AWS credentials for signing, resolved at call time. Abstracted so a
/// provider can be tested with a fake and never touches the real environment,
/// files, or subprocesses.
protocol AWSCredentialProviding: Sendable {
    func resolve() async throws -> AWSCredentials
}

/// A holder for a Data value written on one queue and read on another, gated by
/// a DispatchGroup so the write happens-before the read. Marked unchecked so it
/// can cross the concurrency boundary of the subprocess reader.
private final class DataBox: @unchecked Sendable {
    var data = Data()
}

/// Resolves AWS credentials the way the AWS CLI and SDKs do, in a narrow slice
/// sufficient for Bedrock: environment variables first, then a named profile
/// from `~/.aws/config` and `~/.aws/credentials`. A profile may carry static
/// keys or a `credential_process` command (for example isengardcli), which is
/// run and its JSON output parsed. No secret is ever persisted; credentials are
/// fetched fresh for each summarization.
struct AWSCredentialResolver: AWSCredentialProviding {
    let profile: String
    let environment: [String: String]
    let configURL: URL
    let credentialsURL: URL
    let runProcess: @Sendable (String, [String]) async throws -> Data

    init(
        profile: String,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        configURL: URL = AWSCredentialResolver.defaultConfigURL,
        credentialsURL: URL = AWSCredentialResolver.defaultCredentialsURL,
        runProcess: @escaping @Sendable (String, [String]) async throws -> Data = AWSCredentialResolver.runProcessDefault
    ) {
        self.profile = profile
        self.environment = environment
        self.configURL = configURL
        self.credentialsURL = credentialsURL
        self.runProcess = runProcess
    }

    static var defaultConfigURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".aws/config")
    }

    static var defaultCredentialsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".aws/credentials")
    }

    func resolve() async throws -> AWSCredentials {
        // 1. Environment variables take precedence, matching the AWS SDKs.
        if let accessKey = nonEmpty(environment["AWS_ACCESS_KEY_ID"]),
           let secretKey = nonEmpty(environment["AWS_SECRET_ACCESS_KEY"]) {
            return AWSCredentials(
                accessKeyId: accessKey,
                secretAccessKey: secretKey,
                sessionToken: nonEmpty(environment["AWS_SESSION_TOKEN"])
            )
        }

        // 2. Resolve the profile name (an empty configured name means the
        //    AWS_PROFILE environment value, or "default").
        let name = profile.isEmpty ? (nonEmpty(environment["AWS_PROFILE"]) ?? "default") : profile
        let fields = profileFields(name: name)

        // 3. Static keys on the profile win over a credential_process.
        if let accessKey = nonEmpty(fields["aws_access_key_id"]),
           let secretKey = nonEmpty(fields["aws_secret_access_key"]) {
            return AWSCredentials(
                accessKeyId: accessKey,
                secretAccessKey: secretKey,
                sessionToken: nonEmpty(fields["aws_session_token"])
            )
        }

        // 4. A credential_process command produces credentials on demand.
        if let command = nonEmpty(fields["credential_process"]) {
            return try await runCredentialProcess(command)
        }

        throw SummarizationError.notConfigured(
            "No AWS credentials for profile \"\(name)\". Sign in (isengardcli or Midway) "
            + "or set AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY."
        )
    }

    // MARK: - Profile files

    private func profileFields(name: String) -> [String: String] {
        var fields: [String: String] = [:]
        // In ~/.aws/config the section is "[profile NAME]" (or "[default]").
        let configSection = (name == "default") ? "default" : "profile \(name)"
        if let text = try? String(contentsOf: configURL, encoding: .utf8) {
            let parsed = AWSCredentialResolver.parseINI(text)
            fields.merge(parsed[configSection] ?? [:]) { _, new in new }
        }
        // In ~/.aws/credentials the section is just "[NAME]" and, per AWS
        // precedence, its values override the config file.
        if let text = try? String(contentsOf: credentialsURL, encoding: .utf8) {
            let parsed = AWSCredentialResolver.parseINI(text)
            fields.merge(parsed[name] ?? [:]) { _, new in new }
        }
        return fields
    }

    /// Minimal INI parser: section headers in brackets, "key = value" lines,
    /// "#" and ";" comments. Sufficient for AWS config and credentials files.
    static func parseINI(_ text: String) -> [String: [String: String]] {
        var result: [String: [String: String]] = [:]
        var current: String?
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix(";") { continue }
            if line.hasPrefix("[") && line.hasSuffix("]") {
                let section = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                current = section
                if result[section] == nil { result[section] = [:] }
                continue
            }
            guard let section = current, let eq = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<eq]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            result[section, default: [:]][key] = value
        }
        return result
    }

    // MARK: - credential_process

    private func runCredentialProcess(_ command: String) async throws -> AWSCredentials {
        let parts = command.split(separator: " ").map(String.init)
        guard let executable = parts.first else {
            throw SummarizationError.notConfigured("Empty credential_process command")
        }
        let arguments = Array(parts.dropFirst())
        let data: Data
        do {
            data = try await runProcess(executable, arguments)
        } catch let error as SummarizationError {
            throw error
        } catch {
            throw SummarizationError.noAccess("AWS credential_process failed: \(error.localizedDescription)")
        }
        return try AWSCredentialResolver.parseCredentialProcessOutput(data)
    }

    static func parseCredentialProcessOutput(_ data: Data) throws -> AWSCredentials {
        struct Output: Decodable {
            let AccessKeyId: String
            let SecretAccessKey: String
            let SessionToken: String?
        }
        guard let output = try? JSONDecoder().decode(Output.self, from: data) else {
            throw SummarizationError.noAccess("Could not parse AWS credential_process output")
        }
        return AWSCredentials(
            accessKeyId: output.AccessKeyId,
            secretAccessKey: output.SecretAccessKey,
            sessionToken: output.SessionToken
        )
    }

    /// Runs an executable and returns its stdout. Blocking work is wrapped in a
    /// continuation on a background queue; stderr is drained on its own queue so
    /// a large error stream cannot deadlock the stdout read.
    static let runProcessDefault: @Sendable (String, [String]) async throws -> Data = { executable, arguments in
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments
                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe

                let errorBox = DataBox()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global(qos: .utility).async {
                    errorBox.data = errPipe.fileHandleForReading.readDataToEndOfFile()
                    group.leave()
                }

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                group.wait()

                guard process.terminationStatus == 0 else {
                    let errText = String(data: errorBox.data, encoding: .utf8) ?? ""
                    continuation.resume(
                        throwing: SummarizationError.noAccess(
                            "credential_process exited \(process.terminationStatus): \(String(errText.prefix(200)))"
                        )
                    )
                    return
                }
                continuation.resume(returning: outData)
            }
        }
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
