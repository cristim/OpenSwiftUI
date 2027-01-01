public import Foundation
import OpenAttributeGraphShims
import OpenSwiftUICore

// FIXME
struct AccessibilityNodeList {
    var nodes: [AccessibilityNode]
    var version: DisplayList.Version
}

class AccessibilityNode {
    // TODO
}

// MARK: - AccessibilityTraitStorageProxy

@_spi(Private)
@available(OpenSwiftUI_v1_0, *)
public struct AccessibilityTraitStorageProxy: Hashable {
    public let uv_descriptions: [String]
    public let isDefault: Bool
}

// MARK: - AccessibilityVisibilityStorageProxy

@_spi(Private)
@available(OpenSwiftUI_v1_0, *)
public struct AccessibilityVisibilityStorageProxy: Hashable {
    public let isContainer: Bool?
    public let resolvesToHidden: Bool
}

// MARK: - AccessibilityNodeProxy

// TODO
@_spi(Private)
@available(OpenSwiftUI_v1_0, *)
public struct AccessibilityNodeProxy: Identifiable {
    // GUESS: the ID type. Only the Identifiable conformance is known.
    public let id: UUID
    public let isPlatformNode: Bool
    public let identifier: String?
    public let isDisabled: Bool
    public let visibility: AccessibilityVisibilityStorageProxy
    public let inputLabels: [String]?
    public let sortPriority: Double?
    public let customContent: [String: String]?
    public let url: String?
    public let hint: String?
    public let label: String?
    public let value: String?
    public let traits: AccessibilityTraitStorageProxy
    public let actions: [String]?
    public let children: [AccessibilityNodeProxy]
    public let isOpaque: Bool
    public let metadata: [String: String]?

    /// A stub that always returns `nil`, because the data format is unknown.
    public static func deserialize(_ data: Data) -> AccessibilityNodeProxy? {
        _ = logDeserializeStub
        return nil
    }

    private static let logDeserializeStub: Void = Log.externalWarning(
        "AccessibilityNodeProxy.deserialize(_:) is a stub and returns nil"
    )

    static func makeProxyForIdentifiedView(
        with list: AccessibilityNodeList?,
        environment: EnvironmentValues
    ) -> AccessibilityNodeProxy? {
        nil
    }
}

// MARK: - AccessibilityNodesKey [6.4.41]

struct AccessibilityNodesKey: PreferenceKey {
    static let defaultValue = AccessibilityNodeList(nodes: [], version: .init())

    static func reduce(value: inout AccessibilityNodeList, nextValue: () -> AccessibilityNodeList) {
        let next = nextValue()
        value.version.combine(with: next.version)
        value.nodes.append(contentsOf: next.nodes)
    }
}

extension _ViewOutputs {
    @inline(__always)
    var accessibilityNodes: Attribute<AccessibilityNodeList>? {
        get { self[AccessibilityNodesKey.self] }
        set { self[AccessibilityNodesKey.self] = newValue }
    }
}
