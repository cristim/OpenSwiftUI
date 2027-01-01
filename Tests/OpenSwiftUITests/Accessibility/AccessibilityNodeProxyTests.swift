//
//  AccessibilityNodeProxyTests.swift
//  OpenSwiftUITests

import Foundation
@_spi(Private)
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct AccessibilityNodeProxyTests {
    @Test
    func nodeKeepsItsProperties() {
        let traits = AccessibilityTraitStorageProxy(uv_descriptions: ["button"], isDefault: false)
        let visibility = AccessibilityVisibilityStorageProxy(isContainer: true, resolvesToHidden: false)
        let id = UUID()
        func node(label: String, children: [AccessibilityNodeProxy]) -> AccessibilityNodeProxy {
            AccessibilityNodeProxy(
                id: id,
                isPlatformNode: true,
                identifier: "identifier",
                isDisabled: true,
                visibility: visibility,
                inputLabels: ["input"],
                sortPriority: 1.5,
                customContent: ["k": "v"],
                url: "url",
                hint: "hint",
                label: label,
                value: "value",
                traits: traits,
                actions: ["action"],
                children: children,
                isOpaque: true,
                metadata: ["m": "1"]
            )
        }
        let root = node(label: "root", children: [node(label: "child", children: [])])
        #expect(root.id == id)
        #expect(root.isPlatformNode == true)
        #expect(root.identifier == "identifier")
        #expect(root.isDisabled == true)
        #expect(root.visibility == visibility)
        #expect(root.inputLabels == ["input"])
        #expect(root.sortPriority == 1.5)
        #expect(root.customContent == ["k": "v"])
        #expect(root.url == "url")
        #expect(root.hint == "hint")
        #expect(root.label == "root")
        #expect(root.value == "value")
        #expect(root.traits == traits)
        #expect(root.actions == ["action"])
        #expect(root.children.map(\.label) == ["child"])
        #expect(root.isOpaque == true)
        #expect(root.metadata == ["m": "1"])
    }

    @Test
    func storageProxiesCompareAndHashByValue() {
        let traits = AccessibilityTraitStorageProxy(uv_descriptions: ["header"], isDefault: false)
        #expect(Set([
            traits,
            AccessibilityTraitStorageProxy(uv_descriptions: ["header"], isDefault: false),
            AccessibilityTraitStorageProxy(uv_descriptions: ["header"], isDefault: true),
            AccessibilityTraitStorageProxy(uv_descriptions: [], isDefault: false),
        ]).count == 3)
        #expect(Set([
            AccessibilityVisibilityStorageProxy(isContainer: nil, resolvesToHidden: false),
            AccessibilityVisibilityStorageProxy(isContainer: nil, resolvesToHidden: false),
            AccessibilityVisibilityStorageProxy(isContainer: false, resolvesToHidden: false),
            AccessibilityVisibilityStorageProxy(isContainer: nil, resolvesToHidden: true),
        ]).count == 3)
    }

    @Test
    func deserializeReturnsNil() {
        #expect(AccessibilityNodeProxy.deserialize(Data()) == nil)
        #expect(AccessibilityNodeProxy.deserialize(Data("{}".utf8)) == nil)
    }
}
