//
//  FocusedValuesWindowTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@testable import OpenSwiftUI
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private struct TestActionKey: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    fileprivate var testAction: (() -> Void)? {
        get { self[TestActionKey.self] }
        set { self[TestActionKey.self] = newValue }
    }
}

private final class Recorder {
    var names: [String: String] = [:]
    var counts: [String: Int] = [:]
    var bodies = 0
    var sawAction = false
    var performed = 0
    var rename: (() -> Void)?
    var showPane: (() -> Void)?
}

private struct Reader: View {
    @FocusedValue(\.testName) var name
    @FocusedBinding(\.testCount) var count
    let id: String
    let recorder: Recorder

    var body: some View {
        recorder.names[id] = name
        recorder.counts[id] = count
        return Color.red.frame(width: 20, height: 20)
    }
}

private struct CountWindow: View {
    @State private var count: Int
    let id: String
    let recorder: Recorder

    init(count: Int, id: String, recorder: Recorder) {
        _count = State(initialValue: count)
        self.id = id
        self.recorder = recorder
    }

    var body: some View {
        Reader(id: id, recorder: recorder)
            .focusedSceneValue(\.testCount, $count)
    }
}

private struct NamePublisher: View {
    @State private var name = "initial"
    let recorder: Recorder

    var body: some View {
        Reader(id: "pane", recorder: recorder)
            .focusedSceneValue(\.testName, name)
            .onAppear { recorder.rename = { name = "changed" } }
    }
}

private struct PaneWindow: View {
    let recorder: Recorder

    var body: some View {
        VStack {
            Reader(id: "root", recorder: recorder)
            ScrollView { NamePublisher(recorder: recorder) }
        }
    }
}

private struct LatePaneWindow: View {
    @State private var showsPane = false
    let recorder: Recorder

    var body: some View {
        VStack {
            Color.blue.frame(width: 20, height: 20)
                .onAppear { recorder.showPane = { showsPane = true } }
            if showsPane {
                ScrollView { Reader(id: "late", recorder: recorder) }
            }
        }
    }
}

@available(macOS 11.0, *)
private struct ToolbarWindow: View {
    let recorder: Recorder

    var body: some View {
        Color.blue.frame(width: 100, height: 100)
            .focusedSceneValue(\.testName, "a")
            .toolbar {
                ToolbarItem { Reader(id: "toolbar", recorder: recorder) }
            }
    }
}

// The root reads what its pane publishes, and the pane gets a new closure from each root body.
private struct EchoWindow: View {
    @FocusedValue(\.testAction) var action
    let recorder: Recorder

    var body: some View {
        recorder.bodies += 1
        recorder.sawAction = action != nil
        return ScrollView {
            Color.red.frame(width: 20, height: 20)
                .focusedSceneValue(\.testAction) { recorder.performed += 1 }
        }
    }
}

private struct SingleApp<Content: View>: App {
    var content: Content?

    var body: some Scene {
        Window("A", id: "a") { content }
    }
}

private struct PairApp: App {
    var recorder = Recorder()

    var body: some Scene {
        Window("A", id: "a") { CountWindow(count: 1, id: "a", recorder: recorder) }
        Window("B", id: "b") { CountWindow(count: 2, id: "b", recorder: recorder) }
    }
}

@MainActor
private struct Windows {
    let controller: AppWindowsController
    private(set) var windows: [NSWindow] = []

    init(app: some App) {
        _ = NSApplication.shared
        let graph = AppGraph(app: app)
        graph.instantiate()
        controller = AppWindowsController(graph: graph)
        AppWindowsController.shared = controller
        let before = Set(NSApplication.shared.windows.map(ObjectIdentifier.init))
        for item in graph.rootSceneList?.items ?? [] {
            Update.ensure { controller.present(item) }
        }
        windows = NSApplication.shared.windows.filter { !before.contains(ObjectIdentifier($0)) }
    }

    func close() {
        windows.forEach { $0.close() }
        AppWindowsController.shared = nil
    }

    func turn() {
        windows.forEach { $0.contentView?.layoutSubtreeIfNeeded() }
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
    }

    func settle(until condition: () -> Bool) {
        let end = Date().addingTimeInterval(3)
        repeat {
            turn()
        } while !condition() && Date() < end
    }
}

@MainActor
@Suite(.serialized, .disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct FocusedValuesWindowTests {
    @Test
    func eachWindowSeesItsOwnValues() {
        let recorder = Recorder()
        let windows = Windows(app: PairApp(recorder: recorder))
        defer { windows.close() }

        windows.settle { recorder.counts["a"] == 1 && recorder.counts["b"] == 2 }
        #expect(recorder.counts["a"] == 1)
        #expect(recorder.counts["b"] == 2)
    }

    @Test
    func paneStateChangeReachesRootAndPane() throws {
        let recorder = Recorder()
        let windows = Windows(app: SingleApp(content: PaneWindow(recorder: recorder)))
        defer { windows.close() }

        windows.settle { recorder.names["root"] == "initial" && recorder.rename != nil }
        let rename = try #require(recorder.rename)
        rename()
        windows.settle { recorder.names["root"] == "changed" && recorder.names["pane"] == "changed" }
        #expect(recorder.names["root"] == "changed")
        #expect(recorder.names["pane"] == "changed")
    }

    @Test
    func lateHostGetsTheValues() throws {
        let recorder = Recorder()
        // Published outside the view whose state adds the pane, so that adding it feeds nothing.
        let windows = Windows(app: SingleApp(
            content: LatePaneWindow(recorder: recorder).focusedSceneValue(\.testName, "a")
        ))
        defer { windows.close() }

        windows.settle { recorder.showPane != nil }
        // Let the feed finish before the pane exists.
        for _ in 0 ..< 10 { windows.turn() }
        let showPane = try #require(recorder.showPane)
        showPane()
        windows.settle { recorder.names["late"] == "a" }
        #expect(recorder.names["late"] == "a")
    }

    @Test
    @available(macOS 11.0, *)
    func toolbarViewReadsTheValues() {
        let recorder = Recorder()
        let windows = Windows(app: SingleApp(content: ToolbarWindow(recorder: recorder)))
        defer { windows.close() }

        windows.settle { recorder.names["toolbar"] == "a" }
        #expect(recorder.names["toolbar"] == "a")
    }

    @Test
    func readingAndPublishingAClosureStops() {
        let recorder = Recorder()
        let windows = Windows(app: SingleApp(content: EchoWindow(recorder: recorder)))
        defer { windows.close() }

        windows.settle { recorder.sawAction }
        #expect(recorder.sawAction)
        for _ in 0 ..< 10 { windows.turn() }
        let bodies = recorder.bodies
        for _ in 0 ..< 10 { windows.turn() }
        #expect(recorder.bodies == bodies)
    }
}
#endif
