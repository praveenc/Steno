import Foundation
import Security

/// Reads and writes a secret in the macOS Keychain. Abstracted so tests inject a
/// fake and never touch the real Keychain.
protocol SecretStore: Sendable {
    func value(service: String, account: String) -> String?
    func set(_ value: String, service: String, account: String) throws
    func remove(service: String, account: String) throws
}

/// A Keychain operation that returned a non-success status.
enum KeychainError: Error, Equatable {
    case unexpectedStatus(OSStatus)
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

    /// Store or replace the secret for this service and account. Updates the
    /// existing item when present, otherwise adds a new one.
    func set(_ value: String, service: String, account: String) throws {
        let data = Data(value.utf8)
        let identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let updateStatus = SecItemUpdate(
            identity as CFDictionary,
            [kSecValueData as String: data] as CFDictionary
        )
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(updateStatus)
        }
        var addQuery = identity
        addQuery[kSecValueData as String] = data
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainError.unexpectedStatus(addStatus)
        }
    }

    /// Delete the secret for this service and account. A missing item is not an
    /// error: the desired end state (no item) already holds.
    func remove(service: String, account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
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
        case .awsProfile(let name):
            // SigV4 has no bearer token. Return the profile name as a non-empty
            // sentinel so the coordinator guard passes; real credential
            // resolution (and any failure) happens later in the provider.
            return name.isEmpty ? "default" : name
        case .kiroCLI:
            // The kiro-cli provider needs no bearer token; kiro-cli owns auth.
            // Return a fixed non-empty sentinel so the coordinator guard passes;
            // the provider verifies kiro-cli presence and login at call time.
            return "kiro-cli"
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
