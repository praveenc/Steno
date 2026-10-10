import Foundation
import ApplicationServices
import Testing
@testable import StenoCore

// An in-memory AXNode for exercising the caption readers without a live meeting.
// The readers walk `any AXNode`; this value type supplies role, description,
// title, value, and children, and answers `attribute(_:)` for the handful of
// named reads (kAXValueAttribute / kAXTitleAttribute) the WebEx panel and overlay
// readers use for their value-then-title fallback.
struct FakeAXNode: AXNode {
    var role: String
    var desc: String
    var title: String
    var valueText: String
    var kids: [FakeAXNode]
    var isEnabled: Bool
    var frame: CGRect?
    var axPid: pid_t?
    // Diagnostic-only: arbitrary attribute values (rendered strings) and
    // element-array attributes (for example AXChildrenInNavigationOrder) the
    // attribute dump enumerates. The caption readers never touch these.
    var attrs: [String: String]
    var arrays: [String: [FakeAXNode]]

    init(
        role: String = "",
        desc: String = "",
        title: String = "",
        value: String = "",
        enabled: Bool = true,
        frame: CGRect? = nil,
        pid: pid_t? = nil,
        attrs: [String: String] = [:],
        arrays: [String: [FakeAXNode]] = [:],
        children: [FakeAXNode] = []
    ) {
        self.frame = frame
        self.axPid = pid
        self.role = role
        self.desc = desc
        self.title = title
        self.valueText = value
        self.isEnabled = enabled
        self.attrs = attrs
        self.arrays = arrays
        self.kids = children
    }

    var pid: pid_t? { axPid }

    func attribute(_ name: String) -> String? {
        switch name {
        case kAXValueAttribute as String: return valueText.isEmpty ? nil : valueText
        case kAXTitleAttribute as String: return title.isEmpty ? nil : title
        case kAXDescriptionAttribute as String: return desc.isEmpty ? nil : desc
        case kAXRoleAttribute as String: return role.isEmpty ? nil : role
        default: return nil
        }
    }

    var children: [any AXNode] { kids }

    var attributeNames: [String] { Array(attrs.keys) + Array(arrays.keys) }

    func describeAttribute(_ name: String) -> String? {
        if let s = attrs[name] { return s }
        if let a = arrays[name] { return "[\(a.count) elements]" }
        return nil
    }

    func elementArray(_ name: String) -> [any AXNode] { arrays[name] ?? [] }

    // An app root exposes its top-level windows through `windows`; model that by
    // treating an explicitly tagged root's children as windows. For simplicity a
    // node's windows are its children, which matches how the readers pass an app
    // root and then iterate its windows.
    var windows: [any AXNode] { kids }
}

// MARK: - Convenience builders

extension FakeAXNode {
    static func staticText(_ value: String) -> FakeAXNode {
        FakeAXNode(role: "AXStaticText", value: value)
    }

    static func image(speaker: String) -> FakeAXNode {
        FakeAXNode(role: "AXImage", desc: speaker)
    }
}
