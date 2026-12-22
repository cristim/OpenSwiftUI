// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
import OpenSwiftUICore

/// The titles of a tab view's labels, by child.
struct TabTitlesKey: HostPreferenceKey {
    static var defaultValue: [AnyHashable: String] { [:] }

    static func reduce(value: inout [AnyHashable: String], nextValue: () -> [AnyHashable: String]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

/// Reports the text of a tab's label, which is all a tab of `NSTabView` draws.
struct TabTitleReader: MultiViewModifier, PrimitiveViewModifier {
    var id: AnyHashable
    var label: AnyView

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var outputs = body(_Graph(), inputs)
        let list = Attribute(PlatformItemListGenerator(
            flags: TextPlatformItemListFlags.self,
            content: modifier.value[offset: { .of(&$0.label) }],
            inputs: inputs,
            inputsIncludeGeometry: true
        ))
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: TabTitlesKey.self,
            value: Attribute(TabTitle(modifier: modifier.value, list: list))
        )
        return outputs
    }
}

private struct TabTitle: Rule {
    @Attribute var modifier: TabTitleReader
    @Attribute var list: PlatformItemList

    var value: [AnyHashable: String] {
        [modifier.id: list.items.lazy.compactMap { $0.text?.string }.first ?? ""]
    }
}
#endif
