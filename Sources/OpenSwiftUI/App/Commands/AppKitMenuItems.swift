//
//  AppKitMenuItems.swift
//  OpenSwiftUI
//
//  Status: WIP
//
//  Reads the views of a menu as menu items. They are built in a hosting view
//  without a window, where they write what they are to a preference.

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
    case submenu(title: String, isEnabled: Bool, entries: [MenuEntry])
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

    /// `environment` is that of the view the menu belongs to; a command menu
    /// has none.
    func setContent(_ content: AnyView, environment: EnvironmentValues? = nil) {
        if let environment {
            host.inheritedEnvironment = environment
        }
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

// MARK: - AppKitEntriesMenu

/// An NSMenu of some content. It builds its items again only when AppKit asks
/// before showing the menu or searching it for a key equivalent: AppKit
/// validates and walks a copy of the items, which must not change under it.
@preconcurrency
@MainActor
final class AppKitEntriesMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    let reader = MenuReader()
    private let willUpdate: (MenuReader) -> Void
    private var actions: [MenuEntry.Action?] = []
    private var isEnabled: [Bool] = []

    /// `willUpdate` runs before a request of AppKit reads the content.
    /// With `autoenablesItems`, AppKit asks what enables an item, which `.send` needs.
    init(autoenablesItems: Bool = false, willUpdate: @escaping (MenuReader) -> Void) {
        self.willUpdate = willUpdate
        super.init()
        menu.delegate = self
        // Without it, rebuild() sets what is enabled.
        menu.autoenablesItems = autoenablesItems
    }

    /// Cuts the menu's unretained references to this object, which may still be
    /// on screen.
    func detach() {
        menu.delegate = nil
        // An item that is being tracked outlives its removal.
        removeTargets(menu)
        menu.removeAllItems()
    }

    func rebuild() {
        guard menu.delegate === self else {
            return
        }
        actions.removeAll()
        isEnabled.removeAll()
        menu.removeAllItems()
        add(reader.entries(), to: menu)
    }

    private func add(_ entries: [MenuEntry], to menu: NSMenu) {
        for entry in entries {
            let tag = actions.count
            let item = makeMenuItem(entry, tag: tag, target: self, action: #selector(performEntry(_:)))
            switch entry {
            case let .item(_, _, enabled, action):
                actions.append(action)
                isEnabled.append(enabled)
            case let .submenu(title, enabled, children):
                let submenu = NSMenu(title: title)
                submenu.autoenablesItems = menu.autoenablesItems
                if menu.autoenablesItems {
                    // Cocotron disables an auto-enabled item without an action, even when it has a submenu.
                    item.tag = tag
                    item.target = self
                    item.action = #selector(submenuAction(_:))
                    actions.append(nil)
                    isEnabled.append(enabled)
                }
                add(children, to: submenu)
                item.submenu = submenu
            case .separator:
                break
            }
            menu.addItem(item)
        }
    }

    private func removeTargets(_ menu: NSMenu) {
        for item in menu.items {
            item.target = nil
            item.submenu.map(removeTargets)
        }
    }

    @objc(menuNeedsUpdate:)
    func menuNeedsUpdate(_ menu: NSMenu) {
        willUpdate(reader)
        rebuild()
    }

    // Asked before a search for a key equivalent, which sends no
    // menuNeedsUpdate(_:). The search itself then finds the new items.
    @objc(menuHasKeyEquivalent:forEvent:target:action:)
    func menuHasKeyEquivalent(
        _ menu: NSMenu,
        for event: NSEvent,
        target: AutoreleasingUnsafeMutablePointer<AnyObject?>,
        action: UnsafeMutablePointer<Selector?>
    ) -> Bool {
        willUpdate(reader)
        rebuild()
        return false
    }

    @objc
    func submenuAction(_ sender: NSMenuItem) {}

    @objc
    func performEntry(_ sender: NSMenuItem) {
        guard actions.indices.contains(sender.tag),
              let action = actions[sender.tag],
              case let .perform(perform) = action
        else {
            return
        }
        perform()
    }

    // Asked by a menu that enables its items itself, which would otherwise
    // enable every button: this object has its action. Darling declares the
    // method on NSObject and macOS in a protocol, see below.
    #if OPENSWIFTUI_DARLING
    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        let tag = menuItem.tag
        return MainActor.assumeIsolated { isEntryEnabled(tag) }
    }
    #endif

    fileprivate func isEntryEnabled(_ tag: Int) -> Bool {
        isEnabled.indices.contains(tag) && isEnabled[tag]
    }
}

#if !OPENSWIFTUI_DARLING
extension AppKitEntriesMenu: NSMenuItemValidation {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        isEntryEnabled(menuItem.tag)
    }
}
#endif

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

// MARK: - Submenu

/// A Menu inside a menu: its items are those of its content.
struct SubmenuItem<Label: View, Content: View>: View {
    var label: Label
    var content: Content

    var body: some View {
        // The stack makes one view of the content, so the title is added once.
        ZStack {
            _VariadicView.Tree(MenuItemList()) { content }
        }
        .modifier(SubmenuModifier(label: label))
    }
}

private struct SubmenuHostKeys: Rule {
    @Attribute var hostKeys: PreferenceKeys

    var value: PreferenceKeys {
        var keys = hostKeys
        keys.remove(MenuEntriesKey.self)
        return keys
    }
}

private struct SubmenuModifier<Label: View>: MultiViewModifier, PrimitiveViewModifier {
    var label: Label

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        // Request MenuEntriesKey directly and drop it from hostKeys so nested
        // MenuItemList transforms and writers do not run twice.
        var childInputs = inputs
        childInputs.preferences.add(MenuEntriesKey.self)
        childInputs.preferences.hostKeys = Attribute(SubmenuHostKeys(hostKeys: inputs.preferences.hostKeys))
        var outputs = body(_Graph(), childInputs)
        let list = Attribute(PlatformItemListGenerator(
            flags: TextPlatformItemListFlags.self,
            content: modifier.value[offset: { .of(&$0.label) }],
            inputs: inputs,
            inputsIncludeGeometry: true
        ))
        let items = OptionalAttribute(outputs[MenuEntriesKey.self])
        outputs[MenuEntriesKey.self] = nil
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: MenuEntriesKey.self,
            value: Attribute(SubmenuEntry(
                list: list,
                isEnabled: inputs.isEnabled,
                items: items
            ))
        )
        return outputs
    }
}

private struct SubmenuEntry: Rule {
    @Attribute var list: PlatformItemList
    @Attribute var isEnabled: Bool
    @OptionalAttribute var items: [MenuEntry]?

    var value: [MenuEntry] {
        guard let title = list.items.lazy.compactMap({ $0.text?.string }).first, !title.isEmpty else {
            return []
        }
        return [.submenu(title: title, isEnabled: isEnabled, entries: items ?? [])]
    }
}

// MARK: - Button

struct MenuButtonModifier<Label: View>: MultiViewModifier, PrimitiveViewModifier {
    var label: Label
    /// nil for a Menu, whose items are those of the view this modifies.
    var action: (() -> Void)?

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
        let items = OptionalAttribute(outputs[MenuEntriesKey.self])
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: MenuEntriesKey.self,
            value: Attribute(MenuButtonEntry(
                modifier: modifier.value,
                list: list,
                shortcut: inputs.base.keyboardShortcut,
                isEnabled: inputs.isEnabled,
                items: items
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
    @OptionalAttribute var items: [MenuEntry]?

    var value: [MenuEntry] {
        guard let title = list.items.lazy.compactMap({ $0.text?.string }).first, !title.isEmpty else {
            return []
        }
        guard let action = modifier.action else {
            return [.submenu(title: title, isEnabled: isEnabled, entries: items ?? [])]
        }
        return [.item(title: title, shortcut: shortcut, isEnabled: isEnabled, action: .perform(action))]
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
