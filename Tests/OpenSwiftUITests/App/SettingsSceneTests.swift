//
//  SettingsSceneTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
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
}
#endif
