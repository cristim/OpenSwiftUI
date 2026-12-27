// Copyright (C) 2026 Darling contributors

#if os(macOS) || !canImport(Darwin)
import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import Testing

@MainActor
@Suite(.serialized)
struct MenuBarExtraTests {
    private struct ExtrasApp: App {
        static var insertion: Binding<Bool>?

        @State private var isInserted = false

        var body: some Scene {
            ExtrasApp.insertion = $isInserted
            return Group {
                MenuBarExtra("Always") { EmptyView() }
                MenuBarExtra("Sometimes", isInserted: $isInserted) { EmptyView() }
            }
        }
    }

    private struct ExtraAndWindowApp: App {
        var body: some Scene {
            MenuBarExtra("Extra") { EmptyView() }
            WindowGroup(id: "main") { EmptyView() }
        }
    }

    private func graph(of app: some App) -> AppGraph {
        let graph = AppGraph(app: app)
        graph.instantiate()
        return graph
    }

    private func insertions(in graph: AppGraph) -> [Bool] {
        (graph.rootSceneList?.items ?? []).compactMap {
            if case let .menuBarExtra(configuration) = $0.value { configuration.isInserted } else { nil }
        }
    }

    private func item(_ id: String, _ value: SceneList.Item.Value) -> SceneList.Item {
        SceneList.Item(value: value, id: .string(id), version: .init(), environment: .init())
    }

    @Test
    func anExtraIsNoWindow() {
        let view = AnyView(EmptyView())
        let extra = item("extra", .menuBarExtra(MenuBarExtraConfiguration(label: view, content: view, isInserted: true)))
        let window = item("main", .windowGroup(WindowSceneConfiguration(
            attributes: WindowGroupConfigurationAttributes(),
            mainContent: view,
            presentationDataType: nil
        )))
        #expect(SceneList(items: [extra]).primaryItem?.id == nil)
        #expect(SceneList(items: [extra, window]).primaryItem?.id == .string("main"))
        #expect(SceneList(items: [extra, window]).windowScene(id: "extra")?.id == nil)
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func anExtraHasNoWindowAtLaunch() {
        #expect(graph(of: ExtrasApp()).rootSceneList?.primaryItem?.id == nil)
        #expect(graph(of: ExtraAndWindowApp()).rootSceneList?.primaryItem?.id == .string("main"))
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func theBindingInsertsAndRemovesAnExtra() throws {
        let graph = graph(of: ExtrasApp())
        #expect(insertions(in: graph) == [true, false])
        let ids = graph.rootSceneList?.items.map(\.id)
        let insertion = try #require(ExtrasApp.insertion)
        insertion.wrappedValue = true
        Update.ensure { graph.flushTransactions() }
        #expect(insertions(in: graph) == [true, true])
        #expect(graph.rootSceneList?.items.map(\.id) == ids)
        insertion.wrappedValue = false
        Update.ensure { graph.flushTransactions() }
        #expect(insertions(in: graph) == [true, false])
    }
}
#endif
