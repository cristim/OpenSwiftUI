//
//  FocusedValueTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

struct TestNameKey: FocusedValueKey {
    typealias Value = String
}

struct TestCountKey: FocusedValueKey {
    typealias Value = Binding<Int>
}

extension FocusedValues {
    var testName: String? {
        get { self[TestNameKey.self] }
        set { self[TestNameKey.self] = newValue }
    }

    var testCount: Binding<Int>? {
        get { self[TestCountKey.self] }
        set { self[TestCountKey.self] = newValue }
    }
}

private final class Recorder {
    var name: String?
    var count: Int?
    var setCount: ((Int) -> Void)?
    var bodies = 0
}

private struct ReadingCommands: Commands {
    @FocusedValue(\.testName) var name
    @FocusedBinding(\.testCount) var count
    let recorder: Recorder

    var body: some Commands {
        recorder.name = name
        recorder.count = count
        recorder.setCount = { count = $0 }
        return WithCommandFlag(flag: .printing, content: EmptyCommands())
    }
}

private struct ReadingApp: App {
    var recorder = Recorder()

    var body: some Scene {
        WindowGroup { EmptyView() }
            .commands { ReadingCommands(recorder: recorder) }
    }
}

private struct NameOnlyCommands: Commands {
    @FocusedValue(\.testName) var name
    let recorder: Recorder

    var body: some Commands {
        recorder.bodies += 1
        recorder.name = name
        return WithCommandFlag(flag: .printing, content: EmptyCommands())
    }
}

private struct NameOnlyApp: App {
    var recorder = Recorder()

    var body: some Scene {
        WindowGroup { EmptyView() }
            .commands { NameOnlyCommands(recorder: recorder) }
    }
}

private struct HostedNameReader: View {
    @FocusedValue(\.testName) var name
    let recorder: Recorder

    var body: some View {
        recorder.bodies += 1
        recorder.name = name
        return EmptyView()
    }
}

@MainActor
@Suite(.tags(.aigc))
struct FocusedValueTests {
    @Test
    func subscriptRoundTripsAndKeepsTheValueOnNil() {
        var values = FocusedValues()
        #expect(values.testName == nil)
        values.testName = "a"
        #expect(values.testName == "a")
        values.testName = "b"
        values.testName = nil
        #expect(values.testName == "b")
    }

    @Test
    func commandsReadTheAppGraphValues() {
        let recorder = Recorder()
        let graph = AppGraph(app: ReadingApp(recorder: recorder))
        graph.instantiate()

        #expect(graph.supports(.printing))
        #expect(recorder.name == nil)
        #expect(recorder.count == nil)
        // Without a published binding a set does nothing.
        recorder.setCount?(9)

        var stored = 3
        var values = FocusedValues()
        values.testName = "a"
        values.testCount = Binding(get: { stored }, set: { stored = $0 })
        values.seed = VersionSeed(value: 1)
        Update.ensure { graph.focusedValues = values }

        #expect(graph.supports(.printing))
        #expect(recorder.name == "a")
        #expect(recorder.count == 3)
        #expect(stored == 3)
        recorder.setCount?(4)
        #expect(stored == 4)
    }

    @Test
    func unchangedNilFocusedValueDoesNotReevaluateBody() {
        let recorder = Recorder()
        let graph = AppGraph(app: NameOnlyApp(recorder: recorder))
        graph.instantiate()

        #expect(graph.supports(.printing))
        #expect(recorder.bodies == 1)
        #expect(recorder.name == nil)

        var stored = 0
        var unrelated = FocusedValues()
        unrelated.testCount = Binding(get: { stored }, set: { stored = $0 })
        unrelated.seed = VersionSeed(value: 1)
        Update.ensure { graph.focusedValues = unrelated }
        #expect(graph.supports(.printing))
        #expect(recorder.bodies == 1)
        #expect(recorder.name == nil)

        var named = FocusedValues()
        named.testName = "a"
        named.seed = VersionSeed(value: 2)
        Update.ensure { graph.focusedValues = named }
        #expect(graph.supports(.printing))
        #expect(recorder.bodies == 2)
        #expect(recorder.name == "a")

        var sameNamed = FocusedValues()
        sameNamed.testName = "a"
        sameNamed.seed = VersionSeed(value: 3)
        Update.ensure { graph.focusedValues = sameNamed }
        #expect(graph.supports(.printing))
        #expect(recorder.bodies == 2)
        #expect(recorder.name == "a")

        var cleared = FocusedValues()
        cleared.seed = VersionSeed(value: 4)
        Update.ensure { graph.focusedValues = cleared }
        #expect(graph.supports(.printing))
        #expect(recorder.bodies == 3)
        #expect(recorder.name == nil)

        var stillNil = FocusedValues()
        stillNil.testCount = Binding(get: { stored }, set: { stored = $0 })
        stillNil.seed = VersionSeed(value: 5)
        Update.ensure { graph.focusedValues = stillNil }
        #expect(graph.supports(.printing))
        #expect(recorder.bodies == 3)
        #expect(recorder.name == nil)
    }

    @Test
    func settingEqualFocusedValuesDoesNotReevaluateBody() {
        let recorder = Recorder()
        let host = NSHostingView(rootView: HostedNameReader(recorder: recorder))
        host.render(targetTimestamp: nil)
        #expect(recorder.bodies == 1)
        #expect(recorder.name == nil)

        var values = FocusedValues()
        values.testName = "a"
        values.seed = VersionSeed(value: 1)
        Update.ensure { host.viewGraph.setFocusedValues(values) }
        host.render(targetTimestamp: nil)
        #expect(recorder.bodies == 2)
        #expect(recorder.name == "a")

        host.needsLayout = false
        Update.ensure { host.viewGraph.setFocusedValues(values) }
        #expect(!host.needsLayout)
        host.render(targetTimestamp: nil)
        #expect(recorder.bodies == 2)
        #expect(recorder.name == "a")
    }
}

private struct FocusedSceneNameApp: App {
    var body: some Scene {
        Window("A", id: "a") {
            Color.clear.focusedSceneValue(\.testName, "a")
        }
    }
}

extension AppWindowsControllerSuites {
    @MainActor
    @Suite(.serialized, .tags(.aigc))
    struct FocusedValuesToolbarRaceTests {
        @Test
        func childGetsFocusedValuesWhenToolbarRefreshIsPending() throws {
            _ = NSApplication.shared
            let graph = AppGraph(app: FocusedSceneNameApp())
            graph.instantiate()
            let controller = AppWindowsController(graph: graph)
            let previousShared = AppWindowsController.shared
            AppWindowsController.shared = controller
            defer { AppWindowsController.shared = previousShared }

            let before = Set(NSApplication.shared.windows.map(ObjectIdentifier.init))
            let item = try #require(graph.rootSceneList?.primaryItem)
            Update.ensure { controller.present(item) }
            let window = try #require(
                NSApplication.shared.windows.first { !before.contains(ObjectIdentifier($0)) }
            )
            defer { window.close() }

            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))

            let childRecorder = Recorder()
            let child = NSHostingView(rootView: HostedNameReader(recorder: childRecorder))
            child.sceneBridgingOptions = []
            window.contentView?.addSubview(child)

            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            child.render(targetTimestamp: nil)
            #expect(childRecorder.name == "a")
        }
    }
}
#endif
