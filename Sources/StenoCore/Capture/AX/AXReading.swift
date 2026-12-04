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
    /// On-screen frame in global top-left coordinates (the space AX and
    /// ScreenCaptureKit share), or nil when the node reports no position and
    /// size. Locates WebEx's caption window, whose text has no AX element.
    var frame: CGRect? { get }
    /// The owning process, for capture APIs keyed by pid; nil in test fakes.
    var pid: pid_t? { get }
}

extension AXNode {
    var isEnabled: Bool { true }
    var frame: CGRect? { nil }
    var pid: pid_t? { nil }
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
        Self.selfFree((rawValue(kAXChildrenAttribute) as? [AXUIElement]) ?? [], parent: element).map(AXElementNode.init)
    }

    var windows: [any AXNode] {
        Self.selfFree((rawValue(kAXWindowsAttribute) as? [AXUIElement]) ?? [], parent: element).map(AXElementNode.init)
    }

    /// `elements` without any equal to `parent`. While the screen is locked an
    /// app root lists itself as a child and as its only window (macOS 26.7.3,
    /// 2026-12-03); walked as given, each reader re-walks the root at every
    /// level up to its depth cap.
    static func selfFree(_ elements: [AXUIElement], parent: AXUIElement) -> [AXUIElement] {
        elements.filter { !CFEqual($0, parent) }
    }

    var isEnabled: Bool {
        (rawValue(kAXEnabledAttribute) as? Bool) ?? true
    }

    var frame: CGRect? {
        guard let p = rawValue(kAXPositionAttribute), let s = rawValue(kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &origin),
              AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    var pid: pid_t? {
        var p: pid_t = 0
        return AXUIElementGetPid(element, &p) == .success ? p : nil
    }
}

/// The AX application root for a running app with the given bundle id, or nil.
/// Wrapped in a fresh per-poll cache: the readers walk the same tree several
/// times each poll, and every uncached read is a call into the meeting app.
/// Capture roots leave out the menu bars, which no reader uses and which held
/// 906 of an idle Zoom poll's 910 distinct reads (2026-12-03); diagnostics ask
/// for them, since a menu item's state can be evidence (WebEx's captions toggle).
func axAppRoot(bundleId: String, includeMenuBars: Bool = false) -> CachedAXNode? {
    NSWorkspace.shared.runningApplications
        .first { $0.bundleIdentifier == bundleId }
        .map { CachedAXNode(AXElementNode(AXUIElementCreateApplication($0.processIdentifier)), dropsMenuBars: !includeMenuBars) }
}

/// A node that reads each attribute and child list from the node it wraps at
/// most once. In a live Zoom meeting (2026-12-02) one poll's readers made 7,911
/// reads of 1,632 distinct attributes, about 275 ms on the main thread.
/// Only valid for one poll: `axAppRoot` builds a new one each time, so a
/// cached value never outlives the tree it was read from.
final class CachedAXNode: AXNode {
    private let base: any AXNode
    private let dropsMenuBars: Bool
    private var attributes: [String: String?] = [:]

    init(_ base: any AXNode, dropsMenuBars: Bool = false) {
        self.base = base
        self.dropsMenuBars = dropsMenuBars
    }

    lazy var role: String = base.role
    lazy var desc: String = base.desc
    lazy var title: String = base.title
    lazy var valueText: String = base.valueText
    lazy var children: [any AXNode] = wrap(base.children)
    lazy var windows: [any AXNode] = wrap(base.windows)
    lazy var isEnabled: Bool = base.isEnabled
    lazy var frame: CGRect? = base.frame
    lazy var pid: pid_t? = base.pid

    private func wrap(_ nodes: [any AXNode]) -> [any AXNode] {
        let wrapped = nodes.map { CachedAXNode($0, dropsMenuBars: dropsMenuBars) }
        return dropsMenuBars ? wrapped.filter { $0.role != kAXMenuBarRole } : wrapped
    }

    func attribute(_ name: String) -> String? {
        if let cached = attributes[name] { return cached }
        let value = base.attribute(name)
        attributes[name] = value
        return value
    }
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
