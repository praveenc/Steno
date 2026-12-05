import Foundation

/// Supplies AWS credentials for signing, resolved at call time. Abstracted so a
/// provider can be tested with a fake and never touches the real environment,
/// files, or subprocesses.
protocol AWSCredentialProviding: Sendable {
    func resolve() async throws -> AWSCredentials
}

/// Resolves AWS credentials the way the AWS CLI and SDKs do, in a narrow slice
/// sufficient for Bedrock: environment variables first, then a named profile
/// from `~/.aws/config` and `~/.aws/credentials` (or the files named by
/// `AWS_CONFIG_FILE` and `AWS_SHARED_CREDENTIALS_FILE`). A profile may carry static
/// keys or a `credential_process` command (for example isengardcli), which is
/// run and its JSON output parsed. No secret is ever persisted; credentials are
/// fetched fresh for each summarization.
struct AWSCredentialResolver: AWSCredentialProviding {
    let profile: String
    let environment: [String: String]
    let configURL: URL
    let credentialsURL: URL
    /// The home whose `~/.toolbox/bin` and `~/.local/bin` a bare
    /// credential_process command is looked up in.
    let homeDirectory: URL
    let runProcess: @Sendable (String, [String]) async throws -> Data

    init(
        profile: String,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        configURL: URL? = nil,
        credentialsURL: URL? = nil,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        runProcess: @escaping @Sendable (String, [String]) async throws -> Data = AWSCredentialResolver.runProcessDefault
    ) {
        self.profile = profile
        self.environment = environment
        self.configURL = configURL ?? AWSCredentialResolver.configURL(environment: environment)
        self.credentialsURL = credentialsURL ?? AWSCredentialResolver.credentialsURL(environment: environment)
        self.homeDirectory = homeDirectory
        self.runProcess = runProcess
    }

    /// The config file: `AWS_CONFIG_FILE` when set, else `~/.aws/config`.
    static func configURL(environment: [String: String]) -> URL {
        fileURL(environment["AWS_CONFIG_FILE"], default: ".aws/config")
    }

    /// The credentials file: `AWS_SHARED_CREDENTIALS_FILE` when set, else
    /// `~/.aws/credentials`.
    static func credentialsURL(environment: [String: String]) -> URL {
        fileURL(environment["AWS_SHARED_CREDENTIALS_FILE"], default: ".aws/credentials")
    }

    private static func fileURL(_ override: String?, default relative: String) -> URL {
        if let path = override?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty {
            return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(relative)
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
        // The config file is read first so, per AWS precedence, the
        // credentials file's values override it.
        for (url, inConfig) in [(configURL, true), (credentialsURL, false)] {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let parsed = AWSCredentialResolver.parseINI(text)
            for section in parsed.keys.sorted()
            where AWSCredentialResolver.profileName(section: section, inConfig: inConfig) == name {
                fields.merge(parsed[section] ?? [:]) { _, new in new }
            }
        }
        return fields
    }

    /// The profile a section header names, or nil when it names none. In the
    /// config file a profile is "[profile NAME]" or "[default]" (other
    /// sections, such as "[sso-session NAME]", are not profiles); in the
    /// credentials file every section is a profile.
    static func profileName(section: String, inConfig: Bool) -> String? {
        guard inConfig else { return section.isEmpty ? nil : section }
        if section == "default" { return "default" }
        let rest = section.dropFirst("profile".count)
        guard section.hasPrefix("profile"), rest.first?.isWhitespace == true else { return nil }
        let name = rest.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }

    /// The profile names in a config and a credentials file's text: unique,
    /// sorted, with "default" first when present. Only section names are
    /// read, never a value.
    static func profileNames(configText: String?, credentialsText: String?) -> [String] {
        var names = Set<String>()
        for (text, inConfig) in [(configText, true), (credentialsText, false)] {
            guard let text else { continue }
            for section in parseINI(text).keys {
                if let name = profileName(section: section, inConfig: inConfig) { names.insert(name) }
            }
        }
        let others = names.subtracting(["default"]).sorted()
        return names.contains("default") ? ["default"] + others : others
    }

    /// The AWS profiles on this Mac, from the config and credentials files
    /// (honoring `AWS_CONFIG_FILE` and `AWS_SHARED_CREDENTIALS_FILE`).
    static func discoverProfiles(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> [String] {
        profileNames(
            configText: try? String(contentsOf: configURL(environment: environment), encoding: .utf8),
            credentialsText: try? String(contentsOf: credentialsURL(environment: environment), encoding: .utf8)
        )
    }

    /// Minimal INI parser: section headers in brackets, "key = value" lines,
    /// "#" and ";" comments. Sufficient for AWS config and credentials files.
    /// Lines split on any newline: Swift reads "\r\n" as one Character, so a
    /// split on "\n" alone would leave a CRLF file as one line.
    static func parseINI(_ text: String) -> [String: [String: String]] {
        var result: [String: [String: String]] = [:]
        var current: String?
        for rawLine in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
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

    /// Split a `credential_process` command line into argv, honoring single and
    /// double quotes so a quoted path or a quoted argument stays one token. AWS
    /// treats this value as a shell-style command line; this is a deliberately
    /// minimal tokenizer (quotes and whitespace, no variable expansion or escape
    /// processing), which matches how the value is used in practice.
    static func tokenize(_ command: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var inToken = false
        var quote: Character?
        for ch in command {
            if let q = quote {
                if ch == q { quote = nil } else { current.append(ch) }
                continue
            }
            if ch == "\"" || ch == "'" {
                quote = ch
                inToken = true
                continue
            }
            if ch == " " || ch == "\t" || ch == "\n" {
                if inToken { tokens.append(current); current = ""; inToken = false }
                continue
            }
            current.append(ch)
            inToken = true
        }
        if inToken { tokens.append(current) }
        return tokens
    }

    // MARK: - credential_process

    private func runCredentialProcess(_ command: String) async throws -> AWSCredentials {
        let parts = AWSCredentialResolver.tokenize(command)
        guard let command = parts.first else {
            throw SummarizationError.notConfigured("Empty credential_process command")
        }
        // Like the AWS CLI, a bare name is looked up on PATH; a name with a
        // slash is a path and is used as is.
        guard let executable = command.contains("/") ? command
            : AWSCredentialResolver.findOnPath(command, path: environment["PATH"], home: homeDirectory) else {
            throw SummarizationError.notConfigured(
                "AWS credential_process command \"\(command)\" was not found on PATH. "
                + "Use its full path in the profile."
            )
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

    /// The first executable file named `name` in the `path` dirs, then in the
    /// standard install dirs, which matter because an app launched from Finder
    /// gets a minimal PATH that omits Homebrew and per-user tool dirs.
    static func findOnPath(_ name: String, path: String?, home: URL) -> String? {
        let standard = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]
            + [".toolbox/bin", ".local/bin"].map { home.appendingPathComponent($0).path }
        let dirs = (path ?? "").split(separator: ":").map(String.init) + standard
        let fileManager = FileManager.default
        for dir in dirs where !dir.isEmpty {
            let candidate = (dir as NSString).appendingPathComponent(name)
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: candidate, isDirectory: &isDirectory), !isDirectory.boolValue,
               fileManager.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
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

    /// Runs a credential_process command and returns its stdout, bounded by a
    /// timeout so a hung helper (one waiting on input, a wedged network call)
    /// fails one summarization instead of stalling the single-flight queue.
    /// stderr is drained on its own queue so a large error stream cannot deadlock
    /// the stdout read.
    static let runProcessDefault: @Sendable (String, [String]) async throws -> Data = { executable, arguments in
        try await SubprocessRunner.run(
            executable: executable,
            arguments: arguments,
            timeoutError: { seconds in
                SummarizationError.noAccess(
                    "AWS credential_process did not respond within \(Int(seconds))s and was stopped."
                )
            },
            failure: { status, _ in
                // The helper's stderr is dropped, not clipped: AWS documents that
                // credential helpers can write sensitive data there, and this
                // message reaches the UI and the permanent summarization log.
                SummarizationError.noAccess(
                    "AWS credential_process exited \(status). Run it in a terminal to see its output."
                )
            }
        )
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
