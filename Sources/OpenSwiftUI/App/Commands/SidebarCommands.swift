//
//  SidebarCommands.swift
//  OpenSwiftUI
//
//  Status: WIP
//
//  The title, shortcut and selector of the item are those of
//  OpenSwiftUIProject/OpenSwiftUI (MIT), commit f9839af1
//  (CoreSceneCommands.swift and StandardCommands.swift).

#if os(macOS)
import AppKit
#endif
import OpenSwiftUICore

// MARK: - SidebarCommands

/// The commands that control the app's sidebar, in the View menu.
///
/// The item sends `toggleSidebar:` up the responder chain and is disabled when
/// nothing there answers.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct SidebarCommands: Commands {
    nonisolated public init() {
        _openSwiftUIEmptyStub()
    }

    public var body: some Commands {
        #if os(macOS)
        CommandGroup(initializing: .sidebar) {
            Color.clear.preference(
                key: MenuEntriesKey.self,
                value: [.item(
                    title: "Toggle Sidebar",
                    shortcut: KeyboardShortcut("s", modifiers: [.command, .option]),
                    isEnabled: true,
                    action: .send(Selector(("toggleSidebar:")))
                )]
            )
        }
        #else
        EmptyCommands()
        #endif
    }
}

@available(*, unavailable)
extension SidebarCommands: Sendable {}
