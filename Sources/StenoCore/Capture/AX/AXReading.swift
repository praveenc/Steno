import ApplicationServices
import AppKit

// Thin, read-only wrappers over the macOS Accessibility (AX) API, distilled from
// the proven NoteBuddy capture engines. These do no mutation: no menu presses,
// no clipboard access, no synthesized events. Every reader is a pure tree walk.
//
// All calls happen synchronously on the main actor (from CaptureEngine.tick), so
// AXUIElement never crosses an isolation boundary.

/// Read an arbitrary AX attribute value from an element.
func axValue(_ el: AXUIElement, _ attr: String) -> CFTypeRef? {
    var v: CFTypeRef?
    AXUIElementCopyAttributeValue(el, attr as CFString, &v)
    return v
}

/// Read a string-typed AX attribute from an element.
func axString(_ el: AXUIElement, _ attr: String) -> String? { axValue(el, attr) as? String }

/// Direct children of an AX element.
func axChildren(_ el: AXUIElement) -> [AXUIElement] {
    (axValue(el, kAXChildrenAttribute) as? [AXUIElement]) ?? []
}

/// Top-level windows of an application AX root.
func axWindows(_ app: AXUIElement) -> [AXUIElement] {
    (axValue(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
}

/// AX role of an element (empty string if unavailable).
func axRole(_ el: AXUIElement) -> String { axString(el, kAXRoleAttribute) ?? "" }

/// AX description of an element (empty string if unavailable).
func axDesc(_ el: AXUIElement) -> String { axString(el, kAXDescriptionAttribute) ?? "" }

/// AX title of an element (empty string if unavailable).
func axTitle(_ el: AXUIElement) -> String { axString(el, kAXTitleAttribute) ?? "" }

/// AX value of an element as a string (empty string if unavailable).
func axValueText(_ el: AXUIElement) -> String { axString(el, kAXValueAttribute) ?? "" }

/// The AX application root for a running app with the given bundle id, or nil.
func axAppRoot(bundleId: String) -> AXUIElement? {
    NSWorkspace.shared.runningApplications
        .first { $0.bundleIdentifier == bundleId }
        .map { AXUIElementCreateApplication($0.processIdentifier) }
}

/// Depth-first search for the first element whose description contains `desc`.
func findElement(_ el: AXUIElement, desc: String, maxDepth: Int = 10, depth: Int = 0) -> AXUIElement? {
    guard depth <= maxDepth else { return nil }
    if axDesc(el).contains(desc) { return el }
    for child in axChildren(el) {
        if let found = findElement(child, desc: desc, maxDepth: maxDepth, depth: depth + 1) { return found }
    }
    return nil
}

/// Depth-first search for the first element matching BOTH a role AND a
/// description substring. Role disambiguation matters for Zoom captions: during
/// screen share a floating wrapper WINDOW shares the caption description, so a
/// desc-only match returns the empty wrapper instead of the real AXTable.
func findElement(_ el: AXUIElement, role: String, desc: String, maxDepth: Int = 12, depth: Int = 0) -> AXUIElement? {
    guard depth <= maxDepth else { return nil }
    if axRole(el) == role && axDesc(el).contains(desc) { return el }
    for child in axChildren(el) {
        if let found = findElement(child, role: role, desc: desc, maxDepth: maxDepth, depth: depth + 1) { return found }
    }
    return nil
}
