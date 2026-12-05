import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: the default AWS profile was hard-coded to "001", one person's
// value, and Settings took the profile as free text. The default is now the AWS
// CLI's "default", profiles are discovered from ~/.aws/config and
// ~/.aws/credentials (honoring AWS_CONFIG_FILE and AWS_SHARED_CREDENTIALS_FILE,
// which credential resolution ignored too), and Settings picks from them.

@Suite("AWS profiles (properties)")
struct AWSProfilePropertyTests {
    static let seeds: [UInt64] = Array(1...40)

    // MARK: - Default

    @Test("The default AWS profile is the AWS CLI default, not a personal profile")
    func defaultProfile() throws {
        let d = SummarizationSettings.defaults
        #expect(d.awsProfileName == "default")
        #expect(d.keyReference == .awsProfile("default"))

        // A file without the field takes the new default; a file that has a
        // profile keeps it (the owner's file says "001").
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("summarization-settings.json")
        try Data("{ \"enabled\": true }".utf8).write(to: url)
        #expect(SummarizationSettings.load(from: url).awsProfileName == "default")
        // The owner's real file shape (kiro-cli active, profile remembered).
        try Data("""
        { "awsProfileName": "001", "providerFamily": "kiroCLI", "keyReference": { "kiroCLI": {} },
          "endpointBaseURL": "https://kiro-cli.local", "model": "claude-opus-5.5" }
        """.utf8).write(to: url)
        let kept = SummarizationSettings.load(from: url)
        #expect(kept.awsProfileName == "001")
        #expect(kept.keyReference == .kiroCLI)
    }

    // MARK: - Environment overrides in credential resolution

    @Test("Credential resolution reads the files named by AWS_CONFIG_FILE and AWS_SHARED_CREDENTIALS_FILE")
    func resolverHonorsFileOverrides() async throws {
        for seed in Self.seeds.prefix(10) {
            var rng = SplitMix64(seed: seed)
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let name = Self.name(&rng)
            let key = "AKIA\(UInt32.random(in: 0...UInt32.max, using: &rng))"
            let inCredentials = Bool.random(using: &rng)
            let file = dir.appendingPathComponent(inCredentials ? "creds-\(seed)" : "conf-\(seed)")
            let header = inCredentials ? "[\(name)]" : (name == "default" ? "[default]" : "[profile \(name)]")
            try Data("\(header)\naws_access_key_id = \(key)\naws_secret_access_key = s\(seed)\n".utf8).write(to: file)
            let env = [inCredentials ? "AWS_SHARED_CREDENTIALS_FILE" : "AWS_CONFIG_FILE": file.path]
            let resolver = AWSCredentialResolver(
                profile: name,
                environment: env,
                runProcess: { _, _ in Issue.record("runProcess should not be called"); return Data() }
            )
            let creds = try await resolver.resolve()
            #expect(creds.accessKeyId == key, "seed \(seed) name \(name) credentials file \(inCredentials)")
        }
    }

    // MARK: - Discovery

    /// A random config and credentials file pair and the profile names they
    /// hold. Config sections are "[profile X]", "[default]", or non-profile
    /// sections ("[sso-session X]", "[services X]", "[profileX]"); every
    /// credentials section is a profile. Comments, blank lines, padding
    /// inside and around headers, and CRLF line endings are mixed in. Every
    /// value is a SECRET marker that must never come back.
    static func files(_ rng: inout SplitMix64) -> (config: String, credentials: String, expected: Set<String>) {
        var expected = Set<String>()
        let newline = Bool.random(using: &rng) ? "\r\n" : "\n"
        func pad(_ rng: inout SplitMix64) -> String {
            ["", " ", "  ", "\t", " \t "].randomElement(using: &rng)!
        }
        func body(_ rng: inout SplitMix64) -> [String] {
            (0..<Int.random(in: 0...3, using: &rng)).map { i in
                switch Int.random(in: 0..<4, using: &rng) {
                case 0: return "\(pad(&rng))# SECRET comment \(i)"
                case 1: return "; SECRET comment \(i)"
                case 2: return pad(&rng)
                default: return "\(pad(&rng))aws_secret_access_key\(pad(&rng))=\(pad(&rng))SECRET\(UInt32.random(in: 0...UInt32.max, using: &rng))"
                }
            }
        }
        var config: [String] = body(&rng)
        for _ in 0..<Int.random(in: 0...6, using: &rng) {
            let name = Self.name(&rng)
            let header: String
            switch Int.random(in: 0..<5, using: &rng) {
            case 0, 1:
                header = name == "default" ? "default" : "profile\([" ", "  ", "\t"].randomElement(using: &rng)!)\(name)"
                expected.insert(name)
            case 2:
                header = "default"
                expected.insert("default")
            case 3:
                header = ["sso-session", "services"].randomElement(using: &rng)! + " \(name)"
            default:
                header = "profile\(name)"   // no space: not a profile
            }
            config.append("\(pad(&rng))[\(pad(&rng))\(header)\(pad(&rng))]\(pad(&rng))")
            config += body(&rng)
        }
        var credentials: [String] = body(&rng)
        for _ in 0..<Int.random(in: 0...6, using: &rng) {
            let name = Self.name(&rng)
            expected.insert(name)
            credentials.append("\(pad(&rng))[\(pad(&rng))\(name)\(pad(&rng))]")
            credentials += body(&rng)
        }
        return (config.joined(separator: newline), credentials.joined(separator: newline), expected)
    }

    /// The order the picker needs: "default" first when present, then sorted.
    static func ordered(_ names: Set<String>) -> [String] {
        let others = names.subtracting(["default"]).sorted()
        return names.contains("default") ? ["default"] + others : others
    }

    @Test("Profile names come from both files, unique and sorted with default first, and no value leaks")
    func discoversProfileNames() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let (config, credentials, expected) = Self.files(&rng)
            let names = AWSCredentialResolver.profileNames(configText: config, credentialsText: credentials)
            #expect(names == Self.ordered(expected), "seed \(seed)")
            #expect(!names.contains { $0.contains("SECRET") }, "seed \(seed)")
        }
    }

    @Test("A missing file contributes no profiles")
    func missingFiles() {
        #expect(AWSCredentialResolver.profileNames(configText: nil, credentialsText: nil).isEmpty)
        #expect(AWSCredentialResolver.profileNames(configText: "[default]", credentialsText: nil) == ["default"])
        #expect(AWSCredentialResolver.profileNames(configText: nil, credentialsText: "[b]\n[a]") == ["a", "b"])
    }

    @Test("Discovery reads the files named by AWS_CONFIG_FILE and AWS_SHARED_CREDENTIALS_FILE")
    func discoveryHonorsFileOverrides() throws {
        for seed in Self.seeds.prefix(10) {
            var rng = SplitMix64(seed: seed)
            let (config, credentials, expected) = Self.files(&rng)
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let configURL = dir.appendingPathComponent("my-config")
            let credentialsURL = dir.appendingPathComponent("my-credentials")
            try Data(config.utf8).write(to: configURL)
            try Data(credentials.utf8).write(to: credentialsURL)
            let names = AWSCredentialResolver.discoverProfiles(environment: [
                "AWS_CONFIG_FILE": configURL.path,
                "AWS_SHARED_CREDENTIALS_FILE": credentialsURL.path
            ])
            #expect(names == Self.ordered(expected), "seed \(seed)")
        }
    }

    @Test("Resolution finds a profile whose header is padded, in a CRLF file")
    func resolverReadsPaddedCRLFHeader() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let config = dir.appendingPathComponent("config")
        try Data("# c\r\n[ profile  work ]\r\naws_access_key_id = AKIAPAD\r\naws_secret_access_key = s\r\n".utf8).write(to: config)
        let resolver = AWSCredentialResolver(
            profile: "work",
            environment: ["AWS_CONFIG_FILE": config.path, "AWS_SHARED_CREDENTIALS_FILE": dir.appendingPathComponent("none").path],
            runProcess: { _, _ in Data() }
        )
        #expect(try await resolver.resolve().accessKeyId == "AKIAPAD")
    }

    // MARK: - Generators

    static let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789-_.")

    /// A profile name: sometimes "default", sometimes digits like "001", else a
    /// short mixed name.
    static func name(_ rng: inout SplitMix64) -> String {
        switch Int.random(in: 0..<6, using: &rng) {
        case 0: return "default"
        case 1: return String(format: "%03d", Int.random(in: 0...999, using: &rng))
        default:
            let length = Int.random(in: 1...10, using: &rng)
            return String((0..<length).map { _ in alphabet.randomElement(using: &rng)! })
        }
    }
}
