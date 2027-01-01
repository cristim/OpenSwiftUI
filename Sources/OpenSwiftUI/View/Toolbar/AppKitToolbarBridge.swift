// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Foundation
import OpenSwiftUICore

private func appKitFalse<T: ExpressibleByBooleanLiteral>() -> T { false }
private func appKitFalse<T: FixedWidthInteger>() -> T { 0 }

/// A view in a toolbar item that keeps its focus when the item moves to a new toolbar.
@MainActor
protocol ToolbarFocusKeeping: NSView {
    /// Set from the call below until its result has run.
    var movesToNewToolbar: Bool { get }

    /// Called while the view still has the focus. The result gives it back once the new toolbar is set.
    func keepFocusThroughNewToolbar() -> () -> Void
}

@MainActor
class AppKitToolbarDelegateBase: NSObject {
    var identifiers: [NSToolbarItem.Identifier] = []

    #if OPENSWIFTUI_DARLING
    // Darling imports the identifiers as Swift wrappers, but its delegate
    // expects an NSArray of NSStrings at the Objective-C boundary.
    @objc(toolbarDefaultItemIdentifiers:)
    func nativeDefaultItemIdentifiers(_ toolbar: NSToolbar) -> NSArray {
        let names: [NSString] = identifiers.map { NSString(string: $0.rawValue) }
        return NSArray(array: names)
    }

    @objc(toolbarAllowedItemIdentifiers:)
    func nativeAllowedItemIdentifiers(_ toolbar: NSToolbar) -> NSArray {
        nativeDefaultItemIdentifiers(toolbar)
    }
    #endif
}

@MainActor
final class AppKitToolbarBridge: AppKitToolbarDelegateBase, @preconcurrency NSToolbarDelegate {
    private weak var window: NSWindow?
    private var originalToolbar: NSToolbar?
    private var toolbar: NSToolbar?
    private var views: [NSToolbarItem.Identifier: AnyView] = [:]
    private var environments: [NSToolbarItem.Identifier: EnvironmentValues] = [:]
    private var nativeItems: [NSToolbarItem.Identifier: NSToolbarItem] = [:]
    private var preferredItemSizes: [NSToolbarItem.Identifier: CGSize] = [:]
    private var survivingHosts: [NSToolbarItem.Identifier: NSHostingView<AnyView>] = [:]
    private var appliedPreferenceSeed: VersionSeed?

    @available(OpenSwiftUI_v2_0, *)
    func update(_ items: [ToolbarPreferenceKey.Item], seed: VersionSeed, in window: NSWindow) {
        if self.window !== window {
            detach()
        }
        guard !items.isEmpty else {
            detach()
            return
        }

        if let toolbar, window.toolbar === toolbar,
           let appliedPreferenceSeed, appliedPreferenceSeed.matches(seed) {
            return
        }
        // Host preferences notify as a group. Only refresh these hosted roots for a
        // new toolbar publication or when the native toolbar needs to be restored.
        appliedPreferenceSeed = seed

        let entries = zip(Self.itemIdentifiers(for: items.map(\.element.id)), items)
            .map { (identifier: $0, item: $1) }
        let leadingAndAutomatic = entries.filter { $0.item.element.placement.kind != .confirmationAction }
        let confirmations = entries.filter { $0.item.element.placement.kind == .confirmationAction }
        let leading = leadingAndAutomatic.filter { $0.item.element.placement.kind == .navigation }
            + leadingAndAutomatic.filter { ![.navigation, .automatic].contains($0.item.element.placement.kind) }
        let automatic = leadingAndAutomatic.filter { $0.item.element.placement.kind == .automatic }
        let newIdentifiers = leading.map(\.identifier) + automatic.map(\.identifier)
            + (confirmations.isEmpty ? [] : [.flexibleSpace]) + confirmations.map(\.identifier)
        views = Dictionary(uniqueKeysWithValues: entries.map { entry in
            let view = entry.item.element.view.styleContext(.toolbar)
                .fixedSize()
            return (entry.identifier, Self.styled(view, by: entry.item.environment))
        })
        environments = Dictionary(uniqueKeysWithValues: entries.map { ($0.identifier, $0.item.environment) })

        if let toolbar, window.toolbar === toolbar, newIdentifiers == identifiers {
            for (identifier, item) in nativeItems {
                configure(item, identifier: identifier)
            }
            return
        }

        if let toolbar, window.toolbar === toolbar {
            toolbar.delegate = nil
        } else {
            originalToolbar = window.toolbar
        }
        let focusRestores = keepHosts(of: Set(newIdentifiers))
        nativeItems.removeAll()
        preferredItemSizes.removeAll()
        identifiers = newIdentifiers
        let toolbar = NSToolbar(identifier: UUID().uuidString)
        toolbar.autosavesConfiguration = appKitFalse()
        toolbar.allowsUserCustomization = appKitFalse()
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        self.window = window
        self.toolbar = toolbar
        window.toolbar = toolbar
        DispatchQueue.main.async { focusRestores.forEach { $0() } }
    }

    func detach() {
        let window = self.window
        let original = originalToolbar
        let toolbar = self.toolbar
        self.window = nil
        originalToolbar = nil
        self.toolbar = nil
        appliedPreferenceSeed = nil
        toolbar?.delegate = nil
        if let window, let toolbar, window.toolbar === toolbar {
            window.toolbar = original
        }
        identifiers.removeAll()
        views.removeAll()
        environments.removeAll()
        nativeItems.removeAll()
        preferredItemSizes.removeAll()
        survivingHosts.removeAll()
    }

    private static func styled(_ view: some View, by environment: EnvironmentValues) -> AnyView {
        guard #available(OpenSwiftUI_v6_0, *) else {
            return AnyView(view)
        }
        return switch environment.toolbarLabelParts {
        case .titleAndIcon: AnyView(view.labelStyle(TitleAndIconLabelStyle()))
        case .iconOnly: AnyView(view.labelStyle(IconOnlyLabelStyle()))
        case .titleOnly: AnyView(view.labelStyle(TitleOnlyLabelStyle()))
        case .automatic, nil: AnyView(view)
        }
    }

    private static let namedPrefix = "org.darlinghq.openswiftui.toolbar.id."

    // An item with an id keeps its identifier when others come and go. Equal
    // ids get a number: the dictionaries here trap on equal keys.
    private static func itemIdentifiers(for ids: [String?]) -> [NSToolbarItem.Identifier] {
        var used: Set<String> = []
        var unnamed = 0
        return ids.map { id in
            let base: String
            if let id {
                base = namedPrefix + id
            } else {
                base = "org.darlinghq.openswiftui.toolbar.\(unnamed)"
                unnamed += 1
            }
            var name = base
            var number = 1
            while !used.insert(name).inserted {
                number += 1
                name = "\(base).\(number)"
            }
            return NSToolbarItem.Identifier(rawValue: name)
        }
    }

    // A new toolbar needs new items. The views of those with an id that stay
    // move to them, with their state. An unnamed item is known by its position
    // only, so its view may be another item's.
    private func keepHosts(of remaining: Set<NSToolbarItem.Identifier>) -> [() -> Void] {
        let named = remaining.filter { $0.rawValue.hasPrefix(Self.namedPrefix) }
        survivingHosts = survivingHosts.filter { named.contains($0.key) }
        var focusRestores: [() -> Void] = []
        for (identifier, item) in nativeItems where named.contains(identifier) {
            if let host = item.view as? NSHostingView<AnyView> {
                // Before the view leaves the window: Darling ends its editing then.
                if let view = Self.focusKeeper(in: host) {
                    focusRestores.append(view.keepFocusThroughNewToolbar())
                }
                survivingHosts[identifier] = host
                item.view = nil
            }
        }
        return focusRestores
    }

    private static func focusKeeper(in host: NSView) -> ToolbarFocusKeeping? {
        var responder: AnyObject? = host.window?.firstResponder
        // The focus of a text field is in the window's editor, whose delegate is the field.
        if let editor = responder as? NSText {
            #if OPENSWIFTUI_DARLING
            responder = editor.delegate() as AnyObject?
            #else
            responder = editor.delegate
            #endif
        }
        guard let view = responder as? ToolbarFocusKeeping, view.isDescendant(of: host) else { return nil }
        return view
    }

    #if !OPENSWIFTUI_DARLING
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        identifiers
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        identifiers
    }

    #endif

    func toolbar(
        _ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        nativeToolbarItem(identifier)
    }

    private func nativeToolbarItem(_ identifier: NSToolbarItem.Identifier) -> NSToolbarItem? {
        guard views[identifier] != nil else { return nil }
        if let item = nativeItems[identifier] { return item }
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.autovalidates = appKitFalse()
        configure(item, identifier: identifier)
        nativeItems[identifier] = item
        return item
    }

    private func configure(_ item: NSToolbarItem, identifier: NSToolbarItem.Identifier) {
        guard let view = views[identifier] else { return }
        let host: NSHostingView<AnyView>
        let existing = item.view as? NSHostingView<AnyView>
        if let reused = existing ?? survivingHosts.removeValue(forKey: identifier) {
            host = reused
            host.rootView = view
        } else {
            host = NSHostingView(rootView: view)
            host.sceneBridgingOptions = []
        }
        if existing == nil {
            item.view = host
        }
        host.inheritedEnvironment = environments[identifier]
        let size = host.idealSize()
        if existing != nil, preferredItemSizes[identifier] == size {
            return
        }
        // Native item setters relayout the attached toolbar synchronously.
        // Record the preferred size before those calls can reenter layout.
        preferredItemSizes[identifier] = size
        host.setFrameSize(size)
        item.minSize = size
        item.maxSize = size
    }
}
#endif
