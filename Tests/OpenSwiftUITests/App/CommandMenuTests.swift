//
//  CommandMenuTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc), .serialized)
struct CommandMenuTests {
    // The app's own state, for a test to change.
    private static var title: Binding<String>?
    private static var showsTools: Binding<Bool>?

    private struct MenusApp: App {
        @State private var name = "Tools"

        var body: some Scene {
            CommandMenuTests.title = $name
            return WindowGroup { EmptyView() }
                .commands {
                    CommandMenu(name) { EmptyView() }
                    CommandMenu("Debug") { EmptyView() }
                }
        }
    }

    private struct ConditionalApp: App {
        @State private var showsTools = true

        var body: some Scene {
            CommandMenuTests.showsTools = $showsTools
            return WindowGroup { EmptyView() }
                .commands {
                    if showsTools {
                        CommandMenu("Tools") { EmptyView() }
                    }
                    CommandMenu("Debug") { EmptyView() }
                }
        }
    }

    private struct RemovedApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commands { CommandMenu("Tools") { EmptyView() } }
                .commandsRemoved()
        }
    }

    private final class Observer: AppGraphObserver {
        var commandChanges = 0

        func scenesDidChange(phaseChanged: Bool) {}

        func commandsDidChange() {
            commandChanges += 1
        }
    }

    private func menus(of graph: AppGraph) -> [CommandGroupPlacement] {
        var resolved = _ResolvedCommands()
        Update.ensure {
            graph.rootCommandsList?.resolveOperations(into: &resolved)
        }
        return resolved.topLevelCommands.map(\.placement)
    }

    private func titles(_ menus: [CommandGroupPlacement]) -> [String] {
        menus.map { $0.name.resolveString(in: EnvironmentValues()) }
    }

    @Test
    func menusKeepTheirOrder() {
        let graph = AppGraph(app: MenusApp())
        graph.instantiate()
        #expect(titles(menus(of: graph)) == ["Tools", "Debug"])
        #expect(Set(menus(of: graph).map(\.id)).count == 2)
    }

    @Test
    func commandsRemovedLeavesNoMenu() {
        let graph = AppGraph(app: RemovedApp())
        graph.instantiate()
        #expect(menus(of: graph).isEmpty)
    }

    @Test
    func menuKeepsItsIdentityWhenTheAppBodyIsEvaluatedAgain() throws {
        let graph = AppGraph(app: MenusApp())
        graph.instantiate()
        let before = menus(of: graph)
        let title = try #require(Self.title)
        title.wrappedValue = "Gadgets"
        Update.ensure { graph.flushTransactions() }
        let after = menus(of: graph)
        #expect(titles(after) == ["Gadgets", "Debug"])
        #expect(after.map(\.id) == before.map(\.id))
    }

    @Test
    func observersHearOfChangedCommandsOnly() throws {
        let graph = AppGraph(app: MenusApp())
        graph.instantiate()
        let observer = Observer()
        graph.addObserver(observer)
        Update.ensure { graph.graphDidChange() }
        let initial = observer.commandChanges
        Update.ensure { graph.graphDidChange() }
        #expect(observer.commandChanges == initial)
        let title = try #require(Self.title)
        title.wrappedValue = "Gadgets"
        Update.ensure { graph.flushTransactions() }
        #expect(observer.commandChanges == initial + 1)
    }

    @Test
    func removingAnOlderMenuByStateRemovesIt() throws {
        let graph = AppGraph(app: ConditionalApp())
        graph.instantiate()
        #expect(titles(menus(of: graph)) == ["Tools", "Debug"])
        let showsTools = try #require(Self.showsTools)
        showsTools.wrappedValue = false
        Update.ensure { graph.flushTransactions() }
        #expect(titles(menus(of: graph)) == ["Debug"])
        showsTools.wrappedValue = true
        Update.ensure { graph.flushTransactions() }
        #expect(titles(menus(of: graph)) == ["Tools", "Debug"])
    }

    @Test
    func resolvingAMenuAddsItAtTheTopLevel() {
        var resolved = _ResolvedCommands()
        CommandMenu("Tools") { EmptyView() }._resolve(into: &resolved)
        #expect(titles(resolved.topLevelCommands.map(\.placement)) == ["Tools"])
    }
}
#endif
