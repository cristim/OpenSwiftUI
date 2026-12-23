//
//  WindowSceneTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct WindowSceneTests {
    private struct WindowApp: App {
        var body: some Scene {
            Window("Fonts", id: "fonts") { EmptyView() }
        }
    }

    private struct TextTitleApp: App {
        var body: some Scene {
            Window(Text(verbatim: "Info"), id: "info") { EmptyView() }
        }
    }

    private func item(_ id: String, _ value: SceneList.Item.Value) -> SceneList.Item {
        SceneList.Item(value: value, id: .string(id), version: .init(), environment: .init())
    }

    private var window: SceneList.Item.Value {
        .singleWindow(WindowSceneConfiguration(
            attributes: SingleWindowConfigurationAttributes(),
            mainContent: AnyView(EmptyView())
        ))
    }

    private func title(of app: some App, id: String) throws -> Text? {
        let graph = AppGraph(app: app)
        graph.instantiate()
        let items = graph.rootSceneList?.items ?? []
        #expect(items.count == 1)
        let item = try #require(items.first)
        #expect(item.id == .string(id))
        guard case let .singleWindow(configuration) = item.value else {
            Issue.record("Expected a single window")
            return nil
        }
        return configuration.title
    }

    @Test
    func windowSceneDeclaresOneTitledItem() throws {
        // A literal title is a localization key, not a verbatim string.
        #expect(try title(of: WindowApp(), id: "fonts") == Text("Fonts" as LocalizedStringKey))
        #expect(try title(of: TextTitleApp(), id: "info") == Text(verbatim: "Info"))
    }

    @Test
    func openWindowFindsAWindowScene() {
        let list = SceneList(items: [item("fonts", window)])
        #expect(list.windowScene(id: "fonts")?.id == .string("fonts"))
        #expect(list.windowGroup(id: "fonts", presenting: Int.self)?.id == nil)
    }

    @Test
    func primaryItemSkipsSettings() {
        let settings = item("settings", .settings(AnyView(EmptyView())))
        let list = SceneList(items: [settings, item("fonts", window)])
        #expect(list.primaryItem?.id == .string("fonts"))
        #expect(SceneList(items: [settings]).primaryItem?.id == nil)
    }
}
#endif
