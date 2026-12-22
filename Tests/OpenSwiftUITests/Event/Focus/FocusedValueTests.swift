//
//  FocusedValueTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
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
}
#endif
