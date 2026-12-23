//
//  SceneCommandsTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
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

    private struct RemovedApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commands { WithCommandFlag(flag: .printing, content: EmptyCommands()) }
                .commandsRemoved()
        }
    }

    private struct AddedAfterRemovalApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commandsRemoved()
                .commands { WithCommandFlag(flag: .printing, content: EmptyCommands()) }
        }
    }

    private struct SiblingApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commands { WithCommandFlag(flag: .printing, content: EmptyCommands()) }
            Settings { EmptyView() }
                .commandsRemoved()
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

    @Test
    func commandsRemovedDropsOnlyTheCommandsInsideIt() {
        #expect(!supportsPrinting(RemovedApp()))
        #expect(supportsPrinting(AddedAfterRemovalApp()))
        #expect(supportsPrinting(SiblingApp()))
    }

    @Test
    func commandsRemovedMarksOnlyItsScene() {
        let graph = AppGraph(app: SiblingApp())
        graph.instantiate()
        let items = graph.rootSceneList?.items ?? []
        #expect(items.map { $0.options.contains(.commandsRemoved) } == [false, true])
    }
}
#endif
