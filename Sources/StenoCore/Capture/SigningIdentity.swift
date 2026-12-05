import Foundation
import Security

/// How the running app is signed. macOS ties the Accessibility and Screen
/// Recording grants to the signing identity: a certificate (the stable "Steno
/// Local Signing" identity) keeps them across rebuilds, while an ad-hoc
/// signature is the binary's own hash, so every rebuild loses them.
enum SigningIdentity {
    /// Read once per launch; the signature cannot change while the app runs.
    static let isAdHoc: Bool = readIsAdHoc()

    /// Whether this process is ad-hoc signed or carries no certificate chain.
    /// Any failure to read the signature counts as ad-hoc, so the user still
    /// sees the rebuild step when Steno cannot tell.
    static func readIsAdHoc() -> Bool {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return true }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return true }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dict = info as? [String: Any] else { return true }
        let flags = (dict[kSecCodeInfoFlags as String] as? NSNumber)?.uint32Value ?? 0
        if flags & SecCodeSignatureFlags.adhoc.rawValue != 0 { return true }
        let certificates = dict[kSecCodeInfoCertificates as String] as? [Any] ?? []
        return certificates.isEmpty
    }
}
