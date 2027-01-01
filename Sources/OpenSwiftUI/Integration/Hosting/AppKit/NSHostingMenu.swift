//
//  NSHostingMenu.swift
//  OpenSwiftUI
//
//  Status: WIP

#if os(macOS)
public import AppKit
import OpenSwiftUICore

// MARK: - NSHostingMenu

/// An NSMenu whose items are those of a SwiftUI view. They are built again
/// before AppKit shows the menu or searches it for a key equivalent, which the
/// menu learns from its delegate.
@available(OpenSwiftUI_v5_4, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
@preconcurrency
@MainActor
open class NSHostingMenu<Content>: NSMenu where Content: View {
    public var rootView: Content {
        didSet {
            setContent()
        }
    }

    // Builds the items, and is their target. Its own menu only passes them on.
    private let entries = AppKitEntriesMenu { _ in }
    // A menu doesn't retain its delegate.
    private let updater = HostingMenuUpdater()

    public init(rootView: Content) {
        self.rootView = rootView
        super.init(title: "")
        // The items say themselves whether they are enabled.
        autoenablesItems = false
        updater.update = { [unowned self] in reload() }
        delegate = updater
        setContent()
    }

    @available(*, unavailable)
    public dynamic required init(coder: NSCoder) {
        preconditionFailure("init(coder:) has not been implemented")
    }

    // NSMenu's copy takes the Swift properties without retaining them. The
    // items are copies of these, since new content would start its state again.
    // A pull-down button shows a copy and performs on the original.
    @objc(copyWithZone:)
    open override func copy(with zone: NSZone? = nil) -> Any {
        let copy = NSHostingMenu(rootView: rootView)
        copy.title = title
        copy.identifier = identifier
        copy.appearance = appearance
        copy.removeAllItems()
        for item in items {
            copy.addItem(item.copy() as! NSMenuItem)
        }
        return copy
    }

    private func setContent() {
        entries.reader.setContent(AnyView(rootView))
        reload()
    }

    private func reload() {
        entries.rebuild()
        let items = entries.menu.items
        entries.menu.removeAllItems()
        removeAllItems()
        for item in items {
            addItem(item)
        }
    }
}

// MARK: - HostingMenuUpdater

// A separate object, so that the menu has no public members of its own for it.
@preconcurrency
@MainActor
private final class HostingMenuUpdater: NSObject, NSMenuDelegate {
    var update: () -> Void = {}

    @objc(menuNeedsUpdate:)
    func menuNeedsUpdate(_ menu: NSMenu) {
        update()
    }

    @objc(menuHasKeyEquivalent:forEvent:target:action:)
    func menuHasKeyEquivalent(
        _ menu: NSMenu,
        for event: NSEvent,
        target: AutoreleasingUnsafeMutablePointer<AnyObject?>,
        action: UnsafeMutablePointer<Selector?>
    ) -> Bool {
        update()
        return false
    }
}
#endif
