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

    @Test
    func mainMenuOpensSettingsAndQuits() throws {
        let target = NSObject()
        let action = #selector(NSObject.copy)
        let menu = makeMainMenu(appName: "Fonts", showsSettings: true, target: target, action: action)
        let appMenu = try #require(menu.items.first?.submenu)
        let settings = try #require(appMenu.items.first)
        #expect(settings.title == "Settings\u{2026}")
        #expect(settings.keyEquivalent == ",")
        #expect(settings.keyEquivalentModifierMask == .command)
        #expect(settings.target === target)
        #expect(settings.action == action)
        let quit = try #require(appMenu.items.last)
        #expect(quit.action == #selector(NSApplication.terminate(_:)))
        #expect(quit.keyEquivalent == "q")
    }

    @Test
    func mainMenuWithoutSettingsItemOnlyQuits() throws {
        let menu = makeMainMenu(
            appName: "Fonts",
            showsSettings: false,
            target: NSObject(),
            action: #selector(NSObject.copy)
        )
        let appMenu = try #require(menu.items.first?.submenu)
        #expect(appMenu.items.map(\.action) == [#selector(NSApplication.terminate(_:))])
    }
}
#endif
