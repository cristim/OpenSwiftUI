//
//  AppKitMainMenu.swift
//  OpenSwiftUI
//
//  Status: WIP

#if os(macOS)
import AppKit
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

// MARK: - StandardMenuItem

struct StandardMenuItem: View {
    var title: String
    var shortcut: KeyboardShortcut?
    var action: MenuEntry.Action

    var body: some View {
        Color.clear.preference(
            key: MenuEntriesKey.self,
            value: [.item(title: title, shortcut: shortcut, isEnabled: true, action: action)]
        )
    }
}

// MARK: - MenuGroups

/// The groups of a menu, with separators between those that have items.
private struct MenuGroups: View {
    struct Group: Identifiable {
        var id: UUID
        var content: AnyView
    }

    var groups: [Group]

    var body: some View {
        // The stack makes one view of the groups, so that all their entries are transformed together.
        ZStack {
            ForEach(groups) { group in
                _VariadicView.Tree(MenuItemList()) { group.content }
                Divider()
            }
        }
        .transformPreference(MenuEntriesKey.self) { entries in
            entries = entries.reduce(into: []) { result, entry in
                if case .separator = entry, result.last.map(\.isSeparator) ?? true {
                    return
                }
                result.append(entry)
            }
            if entries.last?.isSeparator == true {
                entries.removeLast()
            }
        }
    }
}

extension MenuEntry {
    fileprivate var isSeparator: Bool {
        if case .separator = self { true } else { false }
    }
}

// MARK: - AppKitCommandMenus

/// The app menu, then the menus that the commands put anything in: the standard
/// ones, with the app's CommandMenus in their order between View and Window.
@preconcurrency
@MainActor
final class AppKitCommandMenus {
    private struct StandardMenu {
        var title: String
        var groups: [CommandGroupPlacement]
    }

    private static let appGroups: [CommandGroupPlacement] = [
        .appInfo, .appSettings, .systemServices, .appVisibility, .appTermination,
    ]

    private static let leadingMenus = [
        StandardMenu(title: "File", groups: [.newItem, .saveItem, .importExport, .printItem]),
        StandardMenu(title: "Edit", groups: [.undoRedo, .pasteboard, .textEditing]),
        StandardMenu(title: "Format", groups: [.textFormatting]),
        StandardMenu(title: "View", groups: [.toolbar, .sidebar]),
    ]

    private static let trailingMenus = [
        StandardMenu(title: "Window", groups: [.windowSize, .windowArrangement, .singleWindowList, .windowList]),
        StandardMenu(title: "Help", groups: [.help]),
    ]

    private let graph: AppGraph
    private let appName: String
    private(set) var menus: [AppKitCommandMenu] = []
    /// Whether the app changes the standard items or adds any.
    private(set) var hasCommands = false
    private var shownTitles: [String] = []
    private var searchedEvent: NSEvent?

    init(graph: AppGraph, appName: String) {
        self.graph = graph
        self.appName = appName
    }

    /// A search asks every menu in turn, and one update is for all of them.
    fileprivate func update(searchedFor event: NSEvent?) {
        if event == nil || event !== searchedEvent {
            update()
        }
        searchedEvent = event
    }

    /// Reads the app's commands again. A menu that stays keeps its items, its
    /// state and its place; `show(in:)` adds and removes whole menus.
    func update() {
        var resolved = _ResolvedCommands()
        Update.ensure {
            // A change of the app's state may not have reached the commands yet.
            graph.flushTransactions()
            initializeStandardItems(of: &resolved)
            let commands = graph.rootCommandsList
            commands?.resolveOperations(into: &resolved)
            hasCommands = commands?.items.contains { if case .operation = $0.value { true } else { false } } ?? false
        }
        let previous = menus
        menus = []
        func add(title: String, groups: [CommandGroupPlacement], isStandard: Bool = true) {
            let contents = groups.compactMap { placement in
                resolved.storage[.init(placement: placement)].map {
                    MenuGroups.Group(id: placement.id, content: $0.result.viewContent)
                }
            }
            guard !contents.isEmpty else {
                return
            }
            let id = groups[0].id
            let existing = previous.first { $0.id == id }
            // The items of the standard menus go to the responder chain, which enables them.
            let menu = existing ?? AppKitCommandMenu(id: id, menus: self, autoenablesItems: isStandard)
            menu.setContent(title: title, content: isStandard ? AnyView(MenuGroups(groups: contents)) : contents[0].content)
            if existing == nil {
                menu.rebuild()
            }
            menus.append(menu)
        }
        add(title: appName, groups: Self.appGroups)
        Self.leadingMenus.forEach { add(title: $0.title, groups: $0.groups) }
        for box in resolved.topLevelCommands {
            let title = box.placement.name.resolveString(in: EnvironmentValues())
            add(title: title, groups: [box.placement], isStandard: false)
        }
        Self.trailingMenus.forEach { add(title: $0.title, groups: $0.groups) }
        let removed = previous.filter { old in !menus.contains { $0 === old } }
        removed.forEach { $0.detach() }
        // This may run inside a callback of a removed menu.
        DispatchQueue.main.async {
            withExtendedLifetime(removed) {}
        }
    }

    /// The items that the standard groups have before the app's commands change them.
    ///
    /// Hide Others, Show All and Bring All to Front are missing: Darling's AppKit does nothing for them yet.
    private func initializeStandardItems(of resolved: inout _ResolvedCommands) {
        func initialize(_ placement: CommandGroupPlacement, _ content: some View) {
            let operation = CommandOperation(mutation: .initialize, placement: placement, content: content)
            operation.resolver?(operation, &resolved)
        }
        func item(
            _ title: String,
            _ selector: String,
            _ key: KeyEquivalent? = nil,
            _ modifiers: EventModifiers = .command
        ) -> StandardMenuItem {
            StandardMenuItem(
                title: title,
                shortcut: key.map { KeyboardShortcut($0, modifiers: modifiers) },
                action: .send(Selector((selector)))
            )
        }
        initialize(.appInfo, StandardMenuItem(
            title: "About \(appName)",
            action: .send(#selector(NSApplication.orderFrontStandardAboutPanel(_:)))
        ))
        if let settings = graph.rootSceneList?.settingsItem, !settings.options.contains(.commandsRemoved) {
            initialize(.appSettings, StandardMenuItem(
                title: "Settings\u{2026}",
                shortcut: KeyboardShortcut(","),
                action: .perform { AppWindowsController.openSettings() }
            ))
        }
        initialize(.appVisibility, item("Hide \(appName)", "hide:", "h"))
        initialize(.appTermination, StandardMenuItem(
            title: "Quit \(appName)",
            shortcut: KeyboardShortcut("q"),
            action: .send(#selector(NSApplication.terminate(_:)))
        ))
        // GUESS: with several window groups the item opens the first. The others would need the titles that no group has yet.
        if let group = graph.rootSceneList?.items.first(where: {
            if case .windowGroup = $0.value { !$0.options.contains(.commandsRemoved) } else { false }
        }) {
            initialize(.newItem, StandardMenuItem(
                title: "New Window",
                shortcut: KeyboardShortcut("n"),
                action: .perform { AppWindowsController.openNew(group.id) }
            ))
        }
        initialize(.saveItem, item("Close", "performClose:", "w"))
        initialize(.undoRedo, Group {
            item("Undo", "undo:", "z")
            item("Redo", "redo:", "z", [.command, .shift])
        })
        initialize(.pasteboard, Group {
            item("Cut", "cut:", "x")
            item("Copy", "copy:", "c")
            item("Paste", "paste:", "v")
            item("Paste and Match Style", "pasteAsPlainText:", "v", [.command, .option, .shift])
            item("Delete", "delete:")
            item("Select All", "selectAll:", "a")
        })
        initialize(.windowSize, Group {
            item("Minimize", "performMiniaturize:", "m")
            item("Zoom", "performZoom:")
        })
        initialize(.help, item("\(appName) Help", "showHelp:"))
    }

    func show(in mainMenu: NSMenu) {
        let items = menus.map(\.item)
        let titles = items.map(\.title)
        // Taking a menu out of the bar would close it if it is open.
        guard titles != shownTitles || !mainMenu.items.elementsEqual(items, by: ===) else {
            return
        }
        shownTitles = titles
        mainMenu.removeAllItems()
        for item in items {
            mainMenu.addItem(item)
        }
    }
}

// MARK: - AppKitCommandMenu

/// One menu of the commands.
@preconcurrency
@MainActor
final class AppKitCommandMenu {
    let id: UUID
    let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let content: AppKitEntriesMenu

    init(id: UUID, menus: AppKitCommandMenus, autoenablesItems: Bool) {
        self.id = id
        content = AppKitEntriesMenu(autoenablesItems: autoenablesItems) { [unowned menus] reader in
            menus.update(searchedFor: reader.searchedEvent)
        }
        item.submenu = content.menu
    }

    /// The bar may still show the menu until `show(in:)`.
    func detach() {
        content.detach()
    }

    func setContent(title: String, content view: AnyView) {
        item.title = title
        content.menu.title = title
        content.reader.setContent(view)
    }

    func rebuild() {
        content.rebuild()
    }
}

// MARK: - makeMenuItem

/// The menu item of an entry. A closure is run through `target` and `action`.
@preconcurrency
@MainActor
func makeMenuItem(_ entry: MenuEntry, tag: Int, target: AnyObject, action: Selector) -> NSMenuItem {
    if case let .submenu(title, isEnabled, _) = entry {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = isEnabled
        return item
    }
    guard case let .item(title, shortcut, isEnabled, entryAction) = entry else {
        return .separator()
    }
    let item = NSMenuItem(
        title: title,
        action: nil,
        keyEquivalent: shortcut.map { String($0.key.character) } ?? ""
    )
    if let shortcut {
        let mask = NSEvent.ModifierFlags(shortcut.modifiers)
        #if OPENSWIFTUI_DARLING
        // Darling declares the mask as an unsigned integer.
        item.keyEquivalentModifierMask = UInt32(mask.rawValue)
        #else
        item.keyEquivalentModifierMask = mask
        #endif
    }
    switch entryAction {
    case .perform:
        item.target = target
        item.action = action
    case let .send(selector):
        item.action = selector
    }
    item.tag = tag
    item.isEnabled = isEnabled
    return item
}
#endif
