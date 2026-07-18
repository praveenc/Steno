import SwiftUI

/// Labeled placeholder shown by a surface until its own feature change
/// replaces it. Keeps the shell verifiable before any feature logic exists.
struct SurfacePlaceholder: View {
    let surface: Surface

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: surface.systemImage)
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(surface.title)
                .font(.largeTitle.weight(.semibold))
            Text("Coming soon")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(surface.title)
    }
}
