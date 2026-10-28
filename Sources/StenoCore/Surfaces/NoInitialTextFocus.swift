import SwiftUI
import AppKit

extension View {
    /// Open without a text field focused. AppKit makes the first text field of a
    /// newly shown window or tab the first responder, which opens Settings and
    /// the setup sheet with a focus ring and the field's text selected. Lists and
    /// buttons keep their normal focus; only a field editor is resigned.
    func noInitialTextFocus() -> some View {
        background(ResignTextFocus())
    }
}

private struct ResignTextFocus: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ResignTextFocusView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class ResignTextFocusView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        // AppKit picks the initial first responder after the view joins the
        // window, once the form's fields exist, so check on the next run loop
        // turn. A run loop perform rather than a dispatch so it also runs inside
        // a nested run loop (the snapshot tests).
        perform(#selector(resignTextFocus), with: nil, afterDelay: 0)
    }

    @objc private func resignTextFocus() {
        guard let window, window.firstResponder is NSText else { return }
        window.makeFirstResponder(nil)
    }
}
