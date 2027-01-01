//
//  SidebarCommandsTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc), .serialized)
struct SidebarCommandsTests {
    private struct SidebarApp: App {
        var body: some Scene {
            Settings { EmptyView() }
                .commands {
                    CommandMenu("Tools") { EmptyView() }
                    SidebarCommands()
                }
        }
    }

    private struct TwoScenesApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commands { SidebarCommands() }
            Settings { EmptyView() }
                .commands { SidebarCommands() }
        }
    }

    private struct ViewButtonsApp: App {
        var body: some Scene {
            Settings { EmptyView() }
                .commands {
                    SidebarCommands()
                    CommandGroup(after: .sidebar) {
                        Button("On") {}
                        Button("Off") {}
                            .disabled(true)
                    }
                }
        }
    }

    private struct RemovedApp: App {
        var body: some Scene {
            Settings { EmptyView() }
                .commands { SidebarCommands() }
                .commandsRemoved()
        }
    }

    private final class SidebarDelegate: NSObject, NSApplicationDelegate {
        var toggled = 0

        @objc
        func toggleSidebar(_ sender: Any?) {
            toggled += 1
        }
    }

    private func commandMenus(_ app: some App) -> AppKitCommandMenus {
        _ = NSApplication.shared
        let graph = AppGraph(app: app)
        graph.instantiate()
        let menus = AppKitCommandMenus(graph: graph, appName: "Fonts")
        menus.update()
        return menus
    }

    private func mainMenu(_ menus: AppKitCommandMenus) -> NSMenu {
        let mainMenu = NSMenu()
        menus.show(in: mainMenu)
        return mainMenu
    }

    private func pressOptionCommandS(_ mainMenu: NSMenu) {
        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .option],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "s",
            charactersIgnoringModifiers: "s",
            isARepeat: false,
            keyCode: 1
        )!
        _ = mainMenu.performKeyEquivalent(with: event)
    }

    @Test
    func theViewMenuComesBeforeTheCommandMenus() throws {
        let menus = commandMenus(SidebarApp())
        let mainMenu = mainMenu(menus)
        #expect(mainMenu.items.dropFirst().map(\.title) == ["File", "Edit", "View", "Tools", "Window", "Help"])
        let viewMenu = try #require(mainMenu.items[3].submenu)
        let item = try #require(viewMenu.items.first)
        #expect(viewMenu.items.count == 1)
        #expect(item.title == "Toggle Sidebar")
        #expect(item.action == Selector(("toggleSidebar:")))
        #expect(item.target == nil)
        #expect(item.keyEquivalent == "s")
        #expect(item.keyEquivalentModifierMask == [.command, .option])
        withExtendedLifetime(menus) {}
    }

    @Test
    func theItemIsEnabledOnlyWithAResponder() throws {
        let application = NSApplication.shared
        let previousDelegate = application.delegate
        defer { application.delegate = previousDelegate }
        application.delegate = nil
        let menus = commandMenus(SidebarApp())
        let mainMenu = mainMenu(menus)
        let viewMenu = try #require(mainMenu.items[3].submenu)
        viewMenu.update()
        #expect(viewMenu.items.first?.isEnabled == false)

        let delegate = SidebarDelegate()
        application.delegate = delegate
        // Before the menu was ever opened or updated again.
        pressOptionCommandS(mainMenu)
        #expect(delegate.toggled == 1)
        viewMenu.update()
        #expect(viewMenu.items.first?.isEnabled == true)
        withExtendedLifetime(menus) {}
    }

    @Test
    func buttonsInTheViewMenuKeepTheirState() throws {
        let menus = commandMenus(ViewButtonsApp())
        let viewMenu = try #require(mainMenu(menus).items[3].submenu)
        viewMenu.update()
        #expect(viewMenu.items.map(\.title) == ["Toggle Sidebar", "On", "Off"])
        #expect(viewMenu.items.dropFirst().map(\.isEnabled) == [true, false])
        withExtendedLifetime(menus) {}
    }

    @Test
    func twoScenesWithSidebarCommandsGiveOneItem() throws {
        let menus = commandMenus(TwoScenesApp())
        let viewMenu = try #require(mainMenu(menus).items[3].submenu)
        #expect(viewMenu.items.map(\.title) == ["Toggle Sidebar"])
        withExtendedLifetime(menus) {}
    }

    @Test
    func commandsRemovedRemovesTheViewMenu() {
        #expect(commandMenus(RemovedApp()).menus.map(\.item.title) == ["Fonts", "File", "Edit", "Window", "Help"])
    }
}
#endif
