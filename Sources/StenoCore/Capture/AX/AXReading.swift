import ApplicationServices
import AppKit

// Thin, read-only wrappers over the macOS Accessibility (AX) API, distilled from
// the proven NoteBuddy capture engines. These do no mutation: no menu presses,
// no clipboard access, no synthesized events. Every reader is a pure tree walk.
//
// The readers walk an `AXNode` rather than a raw `AXUIElement`. In production the
// node is `AXElementNode`, a thin adapter over a real `AXUIElement`; tests supply
// an in-memory tree. This makes every reader exercisable without a live meeting
// while preserving behavior exactly: the adapter reads the same attributes the
// free functions used to read.
//
// All production calls happen synchronously on the main actor (from
// CaptureEngine.tick), so `AXUIElement` never crosses an isolation boundary.

/// The minimal, read-only view of an Accessibility node the caption readers
/// need. `AXElementNode` implements it over a real `AXUIElement`; a test fake
/// implements it over an in-memory tree.
protocol AXNode {
    /// AX role (empty string when unavailable).
    var role: String { get }
    /// AX description (empty string when unavailable).
    var desc: String { get }
    /// AX title (empty string when unavailable).
    var title: String { get }
    /// AX value coerced to a string (empty string when unavailable).
    var valueText: String { get }
    /// An arbitrary string-typed attribute read by name, or nil.
    func attribute(_ name: String) -> String?
    /// Direct children.
    var children: [any AXNode] { get }
    /// Top-level windows, for an application root node.
    var windows: [any AXNode] { get }
    /// Whether the node reports itself enabled. True when the attribute is
    /// absent, which is how AX reports nodes that cannot be disabled. Read
    /// only by diagnostics: a disabled menu item (WebEx's Start or stop closed
    /// captions outside a call) is evidence, not a capture signal.
    var isEnabled: Bool { get }
}

extension AXNode {
    var isEnabled: Bool { true }
}

/// Production `AXNode` backed by a live `AXUIElement`. Each member is exactly the
/// `AXUIElementCopyAttributeValue` read the free functions used to perform.
struct AXElementNode: AXNode {
    let element: AXUIElement

    init(_ element: AXUIElement) { self.element = element }

    private func rawValue(_ attr: String) -> CFTypeRef? {
        var v: CFTypeRef?
        AXUIElementCopyAttributeValue(element, attr as CFString, &v)
        return v
    }

    func attribute(_ name: String) -> String? { rawValue(name) as? String }

    var role: String { attribute(kAXRoleAttribute) ?? "" }
    var desc: String { attribute(kAXDescriptionAttribute) ?? "" }
    var title: String { attribute(kAXTitleAttribute) ?? "" }
    var valueText: String { attribute(kAXValueAttribute) ?? "" }

    var children: [any AXNode] {
        ((rawValue(kAXChildrenAttribute) as? [AXUIElement]) ?? []).map(AXElementNode.init)
    }

    var windows: [any AXNode] {
        ((rawValue(kAXWindowsAttribute) as? [AXUIElement]) ?? []).map(AXElementNode.init)
    }

    var isEnabled: Bool {
        (rawValue(kAXEnabledAttribute) as? Bool) ?? true
    }
}

/// The AX application root for a running app with the given bundle id, or nil.
func axAppRoot(bundleId: String) -> AXElementNode? {
    NSWorkspace.shared.runningApplications
        .first { $0.bundleIdentifier == bundleId }
        .map { AXElementNode(AXUIElementCreateApplication($0.processIdentifier)) }
}

/// Depth-first search for the first node whose description contains `desc`.
func findElement(_ el: any AXNode, desc: String, maxDepth: Int = 10, depth: Int = 0) -> (any AXNode)? {
    guard depth <= maxDepth else { return nil }
    if el.desc.contains(desc) { return el }
    for child in el.children {
        if let found = findElement(child, desc: desc, maxDepth: maxDepth, depth: depth + 1) { return found }
    }
    return nil
}

/// Depth-first search for the first node whose description OR value contains
/// `text`. Some live signals (Zoom's connected-time timer) are exposed as an
/// AXStaticText value, not a description, so a desc-only search misses them; this
/// checks both attributes.
func findElement(_ el: any AXNode, descOrValue text: String, maxDepth: Int = 10, depth: Int = 0) -> (any AXNode)? {
    guard depth <= maxDepth else { return nil }
    if el.desc.contains(text) || el.valueText.contains(text) { return el }
    for child in el.children {
        if let found = findElement(child, descOrValue: text, maxDepth: maxDepth, depth: depth + 1) { return found }
    }
    return nil
}

/// Depth-first search for the first node matching BOTH a role AND a description
/// substring. Role disambiguation matters for Zoom captions: during screen share
/// a floating wrapper WINDOW shares the caption description, so a desc-only match
/// returns the empty wrapper instead of the real AXTable.
func findElement(_ el: any AXNode, role: String, desc: String, maxDepth: Int = 12, depth: Int = 0) -> (any AXNode)? {
    guard depth <= maxDepth else { return nil }
    if el.role == role && el.desc.contains(desc) { return el }
    for child in el.children {
        if let found = findElement(child, role: role, desc: desc, maxDepth: maxDepth, depth: depth + 1) { return found }
    }
    return nil
}
