//
//  PreferenceLayerModifierTests.swift
//  OpenSwiftUICoreTests

import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct PreferenceLayerModifierTests {
    private struct Key: PreferenceKey {
        static let defaultValue = 0
        static func reduce(value: inout Int, nextValue: () -> Int) {}
    }

    // Clients build both modifiers inline, so their stored properties are binary interface.
    @Test
    func storedProperties() {
        let overlay = _OverlayPreferenceModifier<Key, EmptyView>(alignment: .topLeading) { _ in EmptyView() }
        let background = _BackgroundPreferenceModifier<Key, EmptyView>(alignment: .bottomTrailing) { _ in EmptyView() }
        #expect(Mirror(reflecting: overlay).children.map(\.label) == ["transform", "alignment"])
        #expect(Mirror(reflecting: background).children.map(\.label) == ["transform", "alignment"])
        #expect(overlay.alignment == .topLeading)
        #expect(background.alignment == .bottomTrailing)
    }

    @Test
    func defaultAlignment() {
        #expect(_OverlayPreferenceModifier<Key, EmptyView> { _ in EmptyView() }.alignment == .center)
        #expect(_BackgroundPreferenceModifier<Key, EmptyView> { _ in EmptyView() }.alignment == .center)
    }
}
