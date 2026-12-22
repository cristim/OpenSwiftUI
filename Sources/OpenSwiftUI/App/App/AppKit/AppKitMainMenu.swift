//
//  AppKitMainMenu.swift
//  OpenSwiftUI
//
//  Status: WIP

#if os(macOS)
import AppKit
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

// MARK: - SettingsMenuTarget

/// The target of the Settings menu item. The app delegate can't be it: it
/// forwards to the user's delegate, whose menu validation would then decide
/// whether the item is enabled.
@preconcurrency
@MainActor
final class SettingsMenuTarget: NSObject {
    @objc
    func showSettingsWindow(_ sender: Any?) {
        AppWindowsController.openSettings()
    }
}

// MARK: - makeMainMenu

/// The main menu of an app with commands or a Settings scene, before its command
/// menus: an app menu with an item that opens the settings window, if there is
/// one to show, and one that quits.
@preconcurrency
@MainActor
func makeMainMenu(
    appName: String,
    showsSettings: Bool,
    target: AnyObject,
    action: Selector
) -> NSMenu {
    let appMenu = NSMenu(title: appName)
    if showsSettings {
        appMenu.addItem(withTitle: "Settings\u{2026}", action: action, keyEquivalent: ",").target = target
        appMenu.addItem(.separator())
    }
    appMenu.addItem(
        withTitle: "Quit \(appName)",
        action: #selector(NSApplication.terminate(_:)),
        keyEquivalent: "q"
    )
    let mainMenu = NSMenu()
    mainMenu.addItem(withTitle: appName, action: nil, keyEquivalent: "").submenu = appMenu
    return mainMenu
}

// MARK: - AppKitCommandMenus

/// The View menu, if the commands put anything in it, then the menus of the
/// app's CommandMenus in their order.
@preconcurrency
@MainActor
final class AppKitCommandMenus {
    private let graph: AppGraph
    private(set) var menus: [AppKitCommandMenu] = []
    private var shownTitles: [String] = []

    init(graph: AppGraph) {
        self.graph = graph
    }

    /// Reads the app's commands again. A menu that stays keeps its items, its
    /// state and its place; `show(in:)` adds and removes whole menus.
    func update() {
        var resolved = _ResolvedCommands()
        Update.ensure {
            // A change of the app's state may not have reached the commands yet.
            graph.flushTransactions()
            graph.rootCommandsList?.resolveOperations(into: &resolved)
        }
        var boxes = resolved.topLevelCommands
        let viewMenu = CommandGroupPlacementBox(placement: .sidebar)
        if resolved.storage[viewMenu] != nil {
            boxes.insert(viewMenu, at: 0)
        }
        let previous = menus
        menus = boxes.compactMap { box in
            guard let accumulator = resolved.storage[box] else {
                return nil
            }
            let existing = menus.first { $0.id == box.placement.id }
            let isViewMenu = box == viewMenu
            let menu = existing ?? AppKitCommandMenu(
                id: box.placement.id,
                menus: self,
                // Its items go to the responder chain, which enables them.
                autoenablesItems: isViewMenu
            )
            menu.setContent(
                title: isViewMenu ? "View" : box.placement.name.resolveString(in: EnvironmentValues()),
                content: accumulator.result.viewContent
            )
            if existing == nil {
                menu.rebuild()
            }
            return menu
        }
        let removed = previous.filter { old in !menus.contains { $0 === old } }
        removed.forEach { $0.detach() }
        // This may run inside a callback of a removed menu.
        DispatchQueue.main.async {
            withExtendedLifetime(removed) {}
        }
    }

    /// Puts the menus after the app menu.
    func show(in mainMenu: NSMenu) {
        let items = menus.map(\.item)
        let titles = items.map(\.title)
        // Taking a menu out of the bar would close it if it is open.
        guard titles != shownTitles || !mainMenu.items.dropFirst().elementsEqual(items, by: ===) else {
            return
        }
        shownTitles = titles
        while mainMenu.numberOfItems > 1 {
            mainMenu.removeItem(at: 1)
        }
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
        content = AppKitEntriesMenu(autoenablesItems: autoenablesItems) { [unowned menus] _ in menus.update() }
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
