// Copyright (C) 2026 Lubos Dolezel

@_spi(Private)
public import OpenSwiftUICore

// These modifiers take views that describe actions (menu items, a selection action, an accessibility
// representation). Except for the context menu on macOS, each is a stub: the content is recorded in the
// preferences of the view hierarchy, where a consumer can read it, and nothing is presented or exposed by it yet.

/// What a view hierarchy has recorded through the modifiers in this file.
struct ActionContentKey: HostPreferenceKey {
    enum Kind {
        case contextMenu
        case contextAction
        case sectionActions
        case accessibilityRepresentation
    }

    struct Entry {
        let kind: Kind
        let content: AnyView
    }

    static var defaultValue: [Entry] { [] }

    static func reduce(value: inout [Entry], nextValue: () -> [Entry]) {
        value.append(contentsOf: nextValue())
    }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Adds a context menu to the view, made of the views in `menuItems`.
    ///
    /// On macOS a right click or a Control click on the view shows the menu; of nested menus, the innermost one
    /// that is enabled and has items. Elsewhere this is a stub that only records the items.
    nonisolated public func contextMenu<MenuItems>(
        @ViewBuilder menuItems: () -> MenuItems
    ) -> some View where MenuItems: View {
        #if os(macOS)
        modifier(ContextMenuItemsModifier(menuItems: AnyView(menuItems())))
        #else
        preference(key: ActionContentKey.self, value: [.init(kind: .contextMenu, content: AnyView(menuItems()))])
        #endif
    }

    /// Registers the action that is performed with the selection of a table or list when the user activates
    /// it with the context action.
    ///
    /// Stub: the action is recorded in the view hierarchy's preferences and is not called; when the system
    /// calls it is not established.
    nonisolated public func contextAction<Selection>(
        forSelectionType selectionType: Selection.Type,
        action: @escaping (Set<Selection>) -> Void
    ) -> some View where Selection: Hashable {
        preference(key: ActionContentKey.self, value: [.init(kind: .contextAction, content: AnyView(EmptyView()))])
    }
}

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Adds actions to the section the view is in.
    ///
    /// Stub: the actions are recorded in the view hierarchy's preferences and are not shown.
    nonisolated public func sectionActions<Content>(
        @ViewBuilder content: () -> Content
    ) -> some View where Content: View {
        preference(key: ActionContentKey.self, value: [.init(kind: .sectionActions, content: AnyView(content()))])
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Replaces the accessibility elements of the view by those of the views of `representation`.
    ///
    /// Stub: the representation is recorded in the view hierarchy's preferences and is not exposed to the
    /// accessibility system.
    nonisolated public func accessibilityRepresentation<Representation>(
        @ViewBuilder representation: () -> Representation
    ) -> some View where Representation: View {
        preference(key: ActionContentKey.self, value: [.init(kind: .accessibilityRepresentation, content: AnyView(representation()))])
    }
}
