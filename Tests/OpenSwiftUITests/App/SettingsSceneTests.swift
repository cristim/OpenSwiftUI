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

    private func appMenu(of app: some App) throws -> NSMenu {
        _ = NSApplication.shared
        let graph = AppGraph(app: app)
        graph.instantiate()
        let menus = AppKitCommandMenus(graph: graph, appName: "Fonts")
        menus.update()
        #expect(menus.menus.count == 1)
        #expect(!menus.hasCommands)
        return try #require(menus.menus.first?.item.submenu)
    }

    @Test
    func appMenuShowsSettingsAndQuits() throws {
        let appMenu = try appMenu(of: SettingsApp())
        #expect(appMenu.items.map(\.title) == ["About Fonts", "", "Settings\u{2026}", "", "Quit Fonts"])
        #expect(appMenu.items[2].keyEquivalent == ",")
        #expect(appMenu.items[2].keyEquivalentModifierMask == .command)
        #expect(appMenu.items[4].action == #selector(NSApplication.terminate(_:)))
        #expect(appMenu.items[4].keyEquivalent == "q")
    }

    @Test
    func appMenuWithoutASettingsSceneHasNoSettingsItem() throws {
        let appMenu = try appMenu(of: WindowApp())
        #expect(appMenu.items.map(\.title) == ["About Fonts", "", "Quit Fonts"])
    }
}
#endif
