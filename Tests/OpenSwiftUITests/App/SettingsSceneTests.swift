//
//  SettingsSceneTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SettingsSceneTests {
    private struct SettingsApp: App {
        var body: some Scene {
            Settings { EmptyView() }
        }
    }

    private struct WindowApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
        }
    }

    private struct RemovedCommandsApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commandsRemoved()
        }
    }

    private struct WindowAndSettingsApp: App {
        var body: some Scene {
            Settings { EmptyView() }
            WindowGroup(id: "main") { EmptyView() }
        }
    }

    private func sceneList(of app: some App) -> SceneList {
        let graph = AppGraph(app: app)
        graph.instantiate()
        return graph.rootSceneList ?? SceneList(items: [])
    }

    @Test
    func settingsDeclaresOneContentSizedItem() throws {
        let list = sceneList(of: SettingsApp())
        #expect(list.items.count == 1)
        let item = try #require(list.settingsItem)
        #expect(item.sizingOptions == [.minSize, .maxSize])
    }

    @Test
    func settingsIsNotShownAtLaunch() {
        #expect(sceneList(of: SettingsApp()).primaryItem?.id == nil)
        let list = sceneList(of: WindowAndSettingsApp())
        #expect(list.primaryItem?.id == .string("main"))
        #expect(list.settingsItem != nil)
    }

    private func menu(_ index: Int, of app: some App) throws -> NSMenu {
        _ = NSApplication.shared
        let graph = AppGraph(app: app)
        graph.instantiate()
        let menus = AppKitCommandMenus(graph: graph, appName: "Fonts")
        menus.update()
        #expect(menus.menus.map(\.item.title) == ["Fonts", "File", "Edit", "Window", "Help"])
        #expect(!menus.hasCommands)
        return try #require(menus.menus[index].item.submenu)
    }

    @Test
    func appMenuShowsSettingsAndQuits() throws {
        let appMenu = try menu(0, of: SettingsApp())
        #expect(appMenu.items.map(\.title) == ["About Fonts", "", "Settings\u{2026}", "", "Hide Fonts", "", "Quit Fonts"])
        #expect(appMenu.items[2].keyEquivalent == ",")
        #expect(appMenu.items[2].keyEquivalentModifierMask == .command)
        #expect(appMenu.items[6].action == #selector(NSApplication.terminate(_:)))
        #expect(appMenu.items[6].keyEquivalent == "q")
    }

    @Test
    func appMenuWithoutASettingsSceneHasNoSettingsItem() throws {
        let appMenu = try menu(0, of: WindowApp())
        #expect(appMenu.items.map(\.title) == ["About Fonts", "", "Hide Fonts", "", "Quit Fonts"])
    }

    @Test
    func aWindowGroupHasANewWindowItem() throws {
        let fileMenu = try menu(1, of: WindowApp())
        #expect(fileMenu.items.map(\.title) == ["New Window", "", "Close"])
        #expect(fileMenu.items[0].keyEquivalent == "n")
        #expect(try menu(1, of: SettingsApp()).items.map(\.title) == ["Close"])
        #expect(try menu(1, of: RemovedCommandsApp()).items.map(\.title) == ["Close"])
    }
}
#endif
