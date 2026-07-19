import Foundation
import Security

/// Reads a secret out of the macOS Keychain. Abstracted so tests inject a fake.
protocol SecretStore: Sendable {
    func value(service: String, account: String) -> String?
}

/// Real Keychain-backed secret store (generic password items).
struct KeychainSecretStore: SecretStore {
    func value(service: String, account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }
}

/// Resolves a `KeyReference` to a bearer token from the environment or the
/// Keychain. A blank value counts as absent, so "set but empty" behaves like
/// "not configured".
struct KeyResolver: Sendable {
    let environment: [String: String]
    let secrets: SecretStore

    init(environment: [String: String] = ProcessInfo.processInfo.environment,
         secrets: SecretStore = KeychainSecretStore()) {
        self.environment = environment
        self.secrets = secrets
    }

    func resolve(_ reference: KeyReference) -> String? {
        switch reference {
        case .environment(let name):
            return nonEmpty(environment[name])
        case .keychain(let service, let account):
            return nonEmpty(secrets.value(service: service, account: account))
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
