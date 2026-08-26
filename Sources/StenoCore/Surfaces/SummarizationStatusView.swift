import SwiftUI

/// Shows the summarization coordinator's current status in one place, shared by
/// the Notes surface and the capture detail popover so the two never drift.
///
/// During a run it shows an indeterminate progress bar: the provider call is a
/// single request with no token streaming, so a real percentage is not
/// available, and a barber-pole bar is the honest signal that work is underway.
/// Every terminal state renders one short, plain-language line.
struct SummarizationStatusView: View {
    let status: SummarizationCoordinator.Status
    var onOpenSummary: (URL) -> Void = { _ in }

    var body: some View {
        switch status {
        case .idle:
            EmptyView()
        case .summarizing:
            VStack(alignment: .leading, spacing: 6) {
                Label("Summarizing the meeting", systemImage: "sparkles")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                ProgressView()
                    .progressViewStyle(.linear)
                    .frame(maxWidth: 460)
            }
        case .done(let url):
            HStack(spacing: 8) {
                Label("Summary ready", systemImage: "doc.text")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Open Summary") { onOpenSummary(url) }
                    .buttonStyle(.link)
                    .controlSize(.small)
            }
        case .failed(let reason):
            Label("Summary failed: \(reason)", systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.orange)
                .frame(maxWidth: 460)
        case .skipped(let reason):
            Label(reason, systemImage: "minus.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
        case .notConfigured:
            Label("Add a provider key to enable summaries", systemImage: "key")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
