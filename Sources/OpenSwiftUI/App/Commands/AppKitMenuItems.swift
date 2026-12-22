//
//  AppKitMenuItems.swift
//  OpenSwiftUI
//
//  Status: WIP
//
//  Reads the views of a CommandMenu as menu items. They are built in a hosting
//  view without a window, where they write what they are to a preference.

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
import OpenSwiftUICore

// MARK: - MenuEntry

enum MenuEntry {
    enum Action {
        case perform(() -> Void)
        /// Sent to nil, for the responder chain to answer.
        case send(Selector)
    }

    case item(title: String, shortcut: KeyboardShortcut?, isEnabled: Bool, action: Action)
    case separator
}

struct MenuEntriesKey: HostPreferenceKey {
    static var defaultValue: [MenuEntry] { [] }

    static func reduce(value: inout [MenuEntry], nextValue: () -> [MenuEntry]) {
        value.append(contentsOf: nextValue())
    }
}

// MARK: - MenuReader

/// The menu items of some content. The content keeps its state for as long as
/// the reader lives.
@preconcurrency
@MainActor
struct MenuReader {
    private let host = NSHostingView(rootView: AnyView(EmptyView()))

    init() {
        host.viewGraph.addPreference(MenuEntriesKey.self)
    }

    func setContent(_ content: AnyView) {
        host.rootView = AnyView(
            _VariadicView.Tree(MenuItemList()) { content }
                .environment(\.collectsMenuItems, true)
                .modifier(MenuItemCollection())
        )
    }

    // A view without a window never updates itself.
    func entries() -> [MenuEntry] {
        Update.ensure {
            host.viewGraph.flushTransactions()
            host.updateGraph()
            return host.viewGraph.preferenceValue(MenuEntriesKey.self)
        }
    }
}

// MARK: - Inputs of the collected content

private struct CollectsMenuItemsKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    var collectsMenuItems: Bool {
        get { self[CollectsMenuItemsKey.self] }
        set { self[CollectsMenuItemsKey.self] = newValue }
    }
}

/// The same, for a view that only sees the graph's inputs.
struct CollectsMenuItemsInput: GraphInput {
    static var defaultValue: Bool { false }
}

private struct MenuItemCollection: PrimitiveViewModifier, _GraphInputsModifier {
    static func _makeInputs(modifier: _GraphValue<Self>, inputs: inout _GraphInputs) {
        inputs[CollectsMenuItemsInput.self] = true
        inputs.requestedDividerRepresentation = MenuDividerRepresentation.self
    }
}

// A view that writes no entry can't be a menu item. In a stack with a button the
// button's entry hides it.
private struct MenuItemList: _VariadicView.MultiViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        ForEach(children) { child in
            child.transformPreference(MenuEntriesKey.self) { entries in
                if entries.isEmpty {
                    Log.runtimeIssues("A view in a menu can't be a menu item, so it is left out")
                }
            }
        }
    }
}

// MARK: - Button

struct MenuButtonModifier<Label: View>: MultiViewModifier, PrimitiveViewModifier {
    var label: Label
    var action: () -> Void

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
            key: MenuEntriesKey.self,
            value: Attribute(MenuButtonEntry(
                modifier: modifier.value,
                list: list,
                shortcut: inputs.base.keyboardShortcut,
                isEnabled: inputs.isEnabled
            ))
        )
        return outputs
    }
}

private struct MenuButtonEntry<Label: View>: Rule {
    @Attribute var modifier: MenuButtonModifier<Label>
    @Attribute var list: PlatformItemList
    @Attribute var shortcut: KeyboardShortcut?
    @Attribute var isEnabled: Bool

    var value: [MenuEntry] {
        guard let title = list.items.lazy.compactMap({ $0.text?.string }).first, !title.isEmpty else {
            return []
        }
        return [.item(title: title, shortcut: shortcut, isEnabled: isEnabled, action: .perform(modifier.action))]
    }
}

// MARK: - Divider

private struct MenuDividerRepresentation: PlatformDividerRepresentable {
    static func shouldMakeRepresentation(inputs: _ViewInputs) -> Bool {
        true
    }

    static func makeRepresentation(inputs: _ViewInputs, outputs: inout _ViewOutputs) {
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: MenuEntriesKey.self,
            value: GraphHost.currentHost.intern([MenuEntry.separator], for: Self.self, id: .placeholder)
        )
    }
}

// MARK: - Picker

/// Leaves a Picker out of a menu, whose options would otherwise become items.
struct UnsupportedInMenus: MultiViewModifier, PrimitiveViewModifier {
    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        guard inputs.base[CollectsMenuItemsInput.self] else {
            return body(_Graph(), inputs)
        }
        return _ViewOutputs()
    }
}
#endif
