//
//  WindowStyleTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct WindowStyleTests {
    private struct PlainApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
        }
    }

    private struct TitledApp: App {
        // No public initializer takes a title yet.
        private var group: WindowGroup<EmptyView> {
            var group = WindowGroup { EmptyView() }
            group.title = Text("Probe")
            return group
        }

        var body: some Scene {
            group
        }
    }

    private func items(of app: some App) -> [SceneList.Item] {
        let graph = AppGraph(app: app)
        graph.instantiate()
        return graph.rootSceneList?.items ?? []
    }

    private func window(for app: some App) throws -> NSWindow {
        let item = try #require(items(of: app).first)
        let controller = WindowController(NSHostingController(rootView: EmptyView()), item: item)
        return try #require(controller.window)
    }

    @Test
    func windowGroupTitleReachesTheWindow() throws {
        #expect(try window(for: TitledApp()).title == "Probe")
        #expect(try window(for: PlainApp()).title != "Probe")
    }
}
#endif
