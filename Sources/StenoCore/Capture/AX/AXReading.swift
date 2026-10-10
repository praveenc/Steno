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
    /// Every AX attribute name the node exposes (empty when none/unavailable).
    /// Used only by diagnostics to enumerate the hidden Chromium attributes the
    /// caption readers never touch.
    var attributeNames: [String] { get }
    /// The value of `name` rendered compactly for the diagnostic dump, or nil
    /// when the attribute is absent. Strings are prefix-capped, points/sizes/
    /// rects spelled out, arrays summarized by count and element-ness.
    func describeAttribute(_ name: String) -> String?
    /// The nodes held by an element-array (or single-element) attribute such as
    /// AXChildrenInNavigationOrder or AXTitleUIElement, empty when the attribute
    /// is not element-bearing. Lets the diagnostic walk the tree Chromium hides
    /// outside AXChildren.
    func elementArray(_ name: String) -> [any AXNode]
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
    var attributeNames: [String] { [] }
    func describeAttribute(_ name: String) -> String? { nil }
    func elementArray(_ name: String) -> [any AXNode] { [] }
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

    var attributeNames: [String] {
        var names: CFArray?
        guard AXUIElementCopyAttributeNames(element, &names) == .success else { return [] }
        return (names as? [String]) ?? []
    }

    func elementArray(_ name: String) -> [any AXNode] {
        guard let v = rawValue(name) else { return [] }
        let id = CFGetTypeID(v)
        if id == CFArrayGetTypeID() {
            return ((v as? [AXUIElement]) ?? []).map(AXElementNode.init)
        }
        if id == AXUIElementGetTypeID() {
            return [AXElementNode(v as! AXUIElement)]
        }
        return []
    }

    func describeAttribute(_ name: String) -> String? {
        guard let v = rawValue(name) else { return nil }
        let id = CFGetTypeID(v)
        if id == CFStringGetTypeID() { return "\"\((v as! String).prefix(200))\"" }
        if id == CFBooleanGetTypeID() { return (v as! Bool) ? "true" : "false" }
        if id == CFNumberGetTypeID() { return "\(v as! NSNumber)" }
        if id == AXValueGetTypeID() {
            let axv = v as! AXValue
            switch AXValueGetType(axv) {
            case .cgPoint:
                var p = CGPoint.zero; AXValueGetValue(axv, .cgPoint, &p)
                return "point(\(p.x), \(p.y))"
            case .cgSize:
                var s = CGSize.zero; AXValueGetValue(axv, .cgSize, &s)
                return "size(\(s.width), \(s.height))"
            case .cgRect:
                var r = CGRect.zero; AXValueGetValue(axv, .cgRect, &r)
                return "rect(\(r.origin.x), \(r.origin.y), \(r.width), \(r.height))"
            default:
                return "AXValue"
            }
        }
        if id == CFArrayGetTypeID() {
            let arr = (v as? [AnyObject]) ?? []
            let allElements = !arr.isEmpty && arr.allSatisfy { CFGetTypeID($0) == AXUIElementGetTypeID() }
            return "[\(arr.count) \(allElements ? "elements" : "items")]"
        }
        if id == AXUIElementGetTypeID() { return "<element>" }
        return (CFCopyTypeIDDescription(id) as String?).map { "<\($0)>" } ?? "<unknown>"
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
