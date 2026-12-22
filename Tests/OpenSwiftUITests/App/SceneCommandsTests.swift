//
//  SceneCommandsTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SceneCommandsTests {
    // A command flag is the only command content that resolves without menu items.
    private struct CommandsApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commands { WithCommandFlag(flag: .printing, content: EmptyCommands()) }
        }
    }

    private struct PlainApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
        }
    }

    private func supportsPrinting(_ app: some App) -> Bool {
        let graph = AppGraph(app: app)
        graph.instantiate()
        return graph.supports(.printing)
    }

    @Test
    func sceneCommandsReachTheApp() {
        #expect(supportsPrinting(CommandsApp()))
        #expect(!supportsPrinting(PlainApp()))
    }
}
#endif
