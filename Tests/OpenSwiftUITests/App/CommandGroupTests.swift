// Copyright (C) 2026 Darling contributors

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.serialized)
struct CommandGroupTests {
    private struct GroupsApp: App {
        var body: some Scene {
            Settings { EmptyView() }
                .commands {
                    CommandGroup(replacing: .appInfo) { Button("Info") {} }
                    CommandGroup(after: .appInfo) { Button("After") {} }
                    CommandGroup(before: .appTermination) { Button("Before") {} }
                    CommandGroup(replacing: .appSettings) {}
                    CommandGroup(after: .help) { Button("Guide") {} }
                    CommandMenu("Tools") { Button("Tool") {} }
                    CommandGroup(after: .pasteboard) { Button("Copy Link") {} }
                    CommandGroup(after: .undoRedo) { Button("History") {} }
                }
        }
    }

    @Test
    func groupsAreInTheirMenus() {
        _ = NSApplication.shared
        let graph = AppGraph(app: GroupsApp())
        graph.instantiate()
        let menus = AppKitCommandMenus(graph: graph, appName: "Fonts")
        menus.update()
        let mainMenu = NSMenu()
        menus.show(in: mainMenu)
        #expect(menus.hasCommands)
        #expect(mainMenu.items.map(\.title) == ["Fonts", "File", "Edit", "Tools", "Window", "Help"])
        #expect(mainMenu.items.map { $0.submenu?.items.map(\.title) } == [
            ["Info", "After", "", "Hide Fonts", "", "Before", "Quit Fonts"],
            ["Close"],
            [
                "Undo", "Redo", "History", "",
                "Cut", "Copy", "Paste", "Paste and Match Style", "Delete", "Select All", "Copy Link",
            ],
            ["Tool"],
            ["Minimize", "Zoom"],
            ["Fonts Help", "Guide"],
        ])
    }
}
#endif
