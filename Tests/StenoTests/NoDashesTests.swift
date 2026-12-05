import Foundation
import Testing

// 2026-12-04: the owner's rule is no em or en dashes anywhere in the repo, yet
// OpenSpec 1.6.0 wrote an em dash into every agent tool's explore skill and
// prompt. This fails on any U+2013 or U+2014 in a text file, so a later
// `openspec update` that brings one back is caught.
@Suite("No em or en dashes")
struct NoDashesTests {
    /// The package root: Tests/StenoTests/<this file> is three levels down.
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// Build output, packaged apps, git and SwiftPM state, and the changelog,
    /// which is generated and never edited by hand.
    static let skipped: Set<String> = [".build", "dist", ".git", ".swiftpm", "CHANGELOG.md"]
    static let dashes: Set<Character> = ["\u{2013}", "\u{2014}"]

    @Test("No text file in the repo contains U+2013 or U+2014")
    func noDashes() throws {
        #expect(FileManager.default.fileExists(atPath: Self.root.appendingPathComponent("Package.swift").path))
        let hits = try Self.dashLines(under: Self.root)
        #expect(hits.isEmpty, "em or en dashes at:\n\(hits.joined(separator: "\n"))")
    }

    /// "path:line" for every line with a dash, in text files below `dir`.
    /// A file that does not decode as UTF-8 is binary and is skipped.
    static func dashLines(under dir: URL) throws -> [String] {
        let fm = FileManager.default
        var hits: [String] = []
        for name in try fm.contentsOfDirectory(atPath: dir.path).sorted() where !skipped.contains(name) {
            let url = dir.appendingPathComponent(name)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                hits += try dashLines(under: url)
                continue
            }
            guard let data = fm.contents(atPath: url.path), !data.contains(0),
                  let text = String(data: data, encoding: .utf8) else { continue }
            let relative = String(url.path.dropFirst(root.path.count + 1))
            for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()
            where line.contains(where: dashes.contains) {
                hits.append("\(relative):\(index + 1)")
            }
        }
        return hits
    }
}
