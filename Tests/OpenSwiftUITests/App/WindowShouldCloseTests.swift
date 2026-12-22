//
//  WindowShouldCloseTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@_spi(Private) @testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
private var asked: [String] = []

@MainActor
@Suite(.serialized, .tags(.aigc))
struct WindowShouldCloseTests {
    private struct PlainApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
        }
    }

    private struct RefusingApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowShouldClose {
                    asked.append("refusing")
                    return false
                }
        }
    }

    private struct AllowingApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowShouldClose {
                    asked.append("allowing")
                    return true
                }
        }
    }

    // The outer modifier wins.
    private struct NestedApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowShouldClose {
                    asked.append("inner")
                    return true
                }
                .windowShouldClose {
                    asked.append("outer")
                    return false
                }
        }
    }

    // Each closure holds the value its own body saw.
    private struct SecondTimeApp: App {
        @State private var allows = false

        var body: some Scene {
            let seen = allows
            WindowGroup { EmptyView() }
                .windowShouldClose {
                    allows = true
                    return seen
                }
        }
    }

    private struct TwoScenesApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowShouldClose {
                    asked.append("first")
                    return true
                }
            WindowGroup(id: "other") { EmptyView() }
                .windowShouldClose {
                    asked.append("second")
                    return false
                }
        }
    }

    private final class Delegate: NSObject, NSWindowDelegate {}

    private final class AllowingDelegate: NSObject, NSWindowDelegate {
        func windowShouldClose(_ sender: NSWindow) -> Bool { true }
    }

    /// Shows `count` windows of one of the app's scenes, and closes what is left afterwards.
    private func withWindows(
        of app: some App,
        scene: Int = 0,
        count: Int = 1,
        _ body: ([NSWindow]) throws -> Void
    ) throws {
        asked = []
        let graph = AppGraph(app: app)
        graph.instantiate()
        let controller = AppWindowsController(graph: graph)
        let existing = Set(NSApplication.shared.windows.map(ObjectIdentifier.init))
        try Update.ensure {
            let items = try #require(graph.rootSceneList?.items)
            try #require(items.indices.contains(scene))
            let item = items[scene]
            for _ in 0 ..< count {
                controller.present(item)
            }
        }
        let windows = NSApplication.shared.windows.filter {
            $0.isVisible && !existing.contains(ObjectIdentifier($0))
        }
        try #require(windows.count == count)
        defer { windows.forEach { $0.close() } }
        try withExtendedLifetime(controller) {
            try body(windows)
        }
    }

    @Test
    func falseKeepsTheWindow() throws {
        try withWindows(of: RefusingApp()) { windows in
            windows[0].performClose(nil)
            #expect(windows[0].isVisible)
            #expect(asked == ["refusing"])
        }
    }

    @Test
    func trueClosesTheWindow() throws {
        try withWindows(of: AllowingApp()) { windows in
            windows[0].performClose(nil)
            #expect(!windows[0].isVisible)
            #expect(asked == ["allowing"])
        }
    }

    @Test
    func closeDoesNotAsk() throws {
        try withWindows(of: RefusingApp()) { windows in
            windows[0].close()
            #expect(!windows[0].isVisible)
            #expect(asked.isEmpty)
        }
    }

    @Test
    func sceneWithoutTheModifierCloses() throws {
        try withWindows(of: PlainApp()) { windows in
            windows[0].performClose(nil)
            #expect(!windows[0].isVisible)
        }
    }

    @Test
    func outerModifierWins() throws {
        try withWindows(of: NestedApp()) { windows in
            windows[0].performClose(nil)
            #expect(windows[0].isVisible)
            #expect(asked == ["outer"])
        }
    }

    @Test
    func eachWindowOfAGroupAsks() throws {
        try withWindows(of: RefusingApp(), count: 2) { windows in
            windows[0].performClose(nil)
            windows[1].performClose(nil)
            #expect(asked == ["refusing", "refusing"])
            #expect(windows.allSatisfy(\.isVisible))
        }
    }

    @Test
    func eachSceneHasItsOwnClosure() throws {
        try withWindows(of: TwoScenesApp(), scene: 1) { windows in
            windows[0].performClose(nil)
            #expect(windows[0].isVisible)
            #expect(asked == ["second"])
        }
    }

    @Test
    func newestClosureIsAsked() throws {
        try withWindows(of: SecondTimeApp()) { windows in
            windows[0].performClose(nil)
            #expect(windows[0].isVisible)
            windows[0].performClose(nil)
            #expect(!windows[0].isVisible)
        }
    }

    @Test
    func appDelegateOfTheWindowStaysInPlace() throws {
        try withWindows(of: RefusingApp()) { windows in
            #expect(windows[0].delegate == nil)
            let delegate = Delegate()
            windows[0].delegate = delegate
            windows[0].performClose(nil)
            #expect(windows[0].isVisible)
            #expect(windows[0].delegate === delegate)
            windows[0].delegate = nil
        }
    }

    @Test
    func delegateWithAnAnswerIsAskedInstead() throws {
        try withWindows(of: RefusingApp()) { windows in
            let delegate = AllowingDelegate()
            windows[0].delegate = delegate
            windows[0].performClose(nil)
            #expect(!windows[0].isVisible)
            #expect(asked.isEmpty)
            withExtendedLifetime(delegate) {}
        }
    }
}
#endif
