import Foundation
#if canImport(AppKit)
import AppKit
#endif
import ApplicationServices

/// Abstraction over the macOS Accessibility permission, so engine and UI logic
/// can be tested without touching the real permission state.
protocol AccessibilityAuthorizing: Sendable {
    var isTrusted: Bool { get }
    func requestPrompt()
    func openSettings()
}

/// Production implementation backed by the Accessibility (AX) APIs.
struct SystemAccessibilityAuthorizer: AccessibilityAuthorizing {
    var isTrusted: Bool { AXIsProcessTrusted() }

    func requestPrompt() {
        // Using the raw option key string avoids CFString bridging ambiguity.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func openSettings() {
        #if canImport(AppKit)
        let path = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: path) {
            NSWorkspace.shared.open(url)
        }
        #endif
    }
}
