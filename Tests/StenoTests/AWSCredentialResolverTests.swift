import Foundation
import Testing
@testable import StenoCore

@Suite("AWS credential resolution")
struct AWSCredentialResolverTests {
    @Test("Environment variables take precedence")
    func fromEnvironment() async throws {
        let resolver = AWSCredentialResolver(
            profile: "001",
            environment: [
                "AWS_ACCESS_KEY_ID": "AKIAENV",
                "AWS_SECRET_ACCESS_KEY": "envsecret",
                "AWS_SESSION_TOKEN": "envtoken"
            ],
            configURL: nowhere(),
            credentialsURL: nowhere(),
            runProcess: failingRunner()
        )
        let creds = try await resolver.resolve()
        #expect(creds.accessKeyId == "AKIAENV")
        #expect(creds.secretAccessKey == "envsecret")
        #expect(creds.sessionToken == "envtoken")
    }

    @Test("Static keys on a named profile are used directly")
    func fromStaticProfile() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let credsURL = dir.appendingPathComponent("credentials")
        try Data("""
        [work]
        aws_access_key_id = AKIASTATIC
        aws_secret_access_key = staticsecret
        """.utf8).write(to: credsURL)

        let resolver = AWSCredentialResolver(
            profile: "work",
            environment: [:],
            configURL: nowhere(),
            credentialsURL: credsURL,
            runProcess: failingRunner()
        )
        let creds = try await resolver.resolve()
        #expect(creds.accessKeyId == "AKIASTATIC")
        #expect(creds.secretAccessKey == "staticsecret")
        #expect(creds.sessionToken == nil)
    }

    @Test("A credential_process command is run and its JSON parsed")
    func fromCredentialProcess() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let configURL = dir.appendingPathComponent("config")
        try Data("""
        [profile 001]
        region = us-west-2
        credential_process = /usr/bin/fake creds --role consoleAccess
        """.utf8).write(to: configURL)

        let json = Data("""
        {"Version":1,"AccessKeyId":"AKIAPROC","SecretAccessKey":"procsecret","SessionToken":"proctoken"}
        """.utf8)

        let resolver = AWSCredentialResolver(
            profile: "001",
            environment: [:],
            configURL: configURL,
            credentialsURL: nowhere(),
            runProcess: { executable, arguments in
                #expect(executable == "/usr/bin/fake")
                #expect(arguments == ["creds", "--role", "consoleAccess"])
                return json
            }
        )
        let creds = try await resolver.resolve()
        #expect(creds.accessKeyId == "AKIAPROC")
        #expect(creds.secretAccessKey == "procsecret")
        #expect(creds.sessionToken == "proctoken")
    }

    @Test("Missing credentials throw not-configured")
    func missingThrows() async throws {
        let resolver = AWSCredentialResolver(
            profile: "ghost",
            environment: [:],
            configURL: nowhere(),
            credentialsURL: nowhere(),
            runProcess: failingRunner()
        )
        await #expect(throws: SummarizationError.self) {
            _ = try await resolver.resolve()
        }
    }

    @Test("Credentials file overrides config for the same key")
    func credentialsOverrideConfig() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let configURL = dir.appendingPathComponent("config")
        let credsURL = dir.appendingPathComponent("credentials")
        try Data("""
        [profile 001]
        aws_access_key_id = FROMCONFIG
        aws_secret_access_key = configsecret
        """.utf8).write(to: configURL)
        try Data("""
        [001]
        aws_access_key_id = FROMCREDS
        aws_secret_access_key = credssecret
        """.utf8).write(to: credsURL)

        let resolver = AWSCredentialResolver(
            profile: "001",
            environment: [:],
            configURL: configURL,
            credentialsURL: credsURL,
            runProcess: failingRunner()
        )
        let creds = try await resolver.resolve()
        #expect(creds.accessKeyId == "FROMCREDS")
        #expect(creds.secretAccessKey == "credssecret")
    }

    @Test("INI parser reads sections, keys, and skips comments")
    func iniParsing() {
        let parsed = AWSCredentialResolver.parseINI("""
        # a comment
        [default]
        key = value
        ; another comment
        [profile 001]
        region = us-west-2
        credential_process = /bin/tool a b
        """)
        #expect(parsed["default"]?["key"] == "value")
        #expect(parsed["profile 001"]?["region"] == "us-west-2")
        #expect(parsed["profile 001"]?["credential_process"] == "/bin/tool a b")
    }

    // MARK: - Helpers

    private func nowhere() -> URL {
        summTempDir().appendingPathComponent("does-not-exist")
    }

    private func failingRunner() -> @Sendable (String, [String]) async throws -> Data {
        { _, _ in
            Issue.record("runProcess should not be called")
            return Data()
        }
    }
}
