import Foundation
import UserNotifications

/// Posts user-facing notifications for capture lifecycle events. Behind a
/// protocol so the capture engine stays testable with a silent spy.
protocol CaptureNotifying: Sendable {
    /// Ask for notification permission up front (safe to call repeatedly).
    func prepare()
    /// A meeting was detected and capture began.
    func recordingStarted(title: String, platform: String)
    /// A session ended and its transcript file was written.
    func transcriptSaved(title: String, lineCount: Int, fileURL: URL)
}

/// No-op notifier: the default for tests, previews, and non-bundled runs.
struct SilentCaptureNotifier: CaptureNotifying {
    func prepare() {}
    func recordingStarted(title: String, platform: String) {}
    func transcriptSaved(title: String, lineCount: Int, fileURL: URL) {}
}

/// Delivers local notifications through UserNotifications.
///
/// Local notifications require a real app bundle (a bundle identifier). When
/// Steno runs unbundled (for example `swift run` during development) there is no
/// bundle identifier and every method no-ops, so this is always safe to use.
struct SystemCaptureNotifier: CaptureNotifying {
    private var isBundled: Bool { Bundle.main.bundleIdentifier != nil }

    func prepare() {
        guard isBundled else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func recordingStarted(title: String, platform: String) {
        post(title: "Recording started", body: "Capturing \(title) on \(platform).")
    }

    func transcriptSaved(title: String, lineCount: Int, fileURL: URL) {
        let lineWord = lineCount == 1 ? "line" : "lines"
        post(
            title: "Transcript saved",
            body: "\(title) (\(lineCount) \(lineWord)) saved to \(fileURL.lastPathComponent)."
        )
    }

    private func post(title: String, body: String) {
        guard isBundled else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
