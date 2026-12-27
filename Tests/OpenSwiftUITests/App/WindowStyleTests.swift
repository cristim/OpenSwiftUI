//
//  WindowStyleTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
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

    private struct HiddenTitleBarApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowStyle(.hiddenTitleBar)
            WindowGroup(id: "other") { EmptyView() }
        }
    }

    private struct UnifiedApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowToolbarStyle(.unified)
        }
    }

    private struct UntitledUnifiedApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowToolbarStyle(.unified(showsTitle: false))
        }
    }

    private struct FloatingApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowLevel(.floating)
                .windowBackgroundDragBehavior(.enabled)
        }
    }

    // The outer modifier wins.
    private struct NormalApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowLevel(.floating)
                .windowLevel(.normal)
                .windowBackgroundDragBehavior(.enabled)
                .windowBackgroundDragBehavior(.disabled)
        }
    }

    private struct DesktopApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowLevel(.desktop)
        }
    }

    private struct AutomaticApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowLevel(.floating)
                .windowBackgroundDragBehavior(.enabled)
                .windowLevel(.automatic)
                .windowBackgroundDragBehavior(.automatic)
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

    @Test
    func hiddenTitleBarAppliesOnlyToItsScene() {
        let items = items(of: HiddenTitleBarApp())
        #expect(items.map(\.hidesTitleBar) == [true, false])
    }

    @Test
    func hiddenTitleBarLetsContentCoverTheTitleBar() throws {
        let window = try window(for: HiddenTitleBarApp())
        #expect(window.styleMask.contains(.fullSizeContentView))
        #expect(window.titlebarAppearsTransparent)
        #expect(window.titleVisibility == .hidden)
    }

    @Test
    func plainWindowKeepsItsTitleBar() throws {
        let window = try window(for: PlainApp())
        #expect(!window.styleMask.contains(.fullSizeContentView))
        #expect(!window.titlebarAppearsTransparent)
        #expect(window.titleVisibility == .visible)
    }

    @Test
    func unifiedToolbarStyleSetsTheWindowStyle() throws {
        #expect(items(of: UnifiedApp()).first?.unifiedToolbarShowsTitle == true)
        #expect(items(of: UntitledUnifiedApp()).first?.unifiedToolbarShowsTitle == false)

        let titled = try window(for: UnifiedApp())
        let untitled = try window(for: UntitledUnifiedApp())
        if #available(macOS 11.0, *) {
            #expect(titled.toolbarStyle == .unified)
            #expect(untitled.toolbarStyle == .unified)
        }
        #expect(titled.titleVisibility == .visible)
        #expect(untitled.titleVisibility == .hidden)
    }

    @Test
    func windowLevelSetsTheWindowLevel() throws {
        #expect(try window(for: FloatingApp()).level == .floating)
        #expect(try window(for: NormalApp()).level == .normal)
        #expect(try window(for: DesktopApp()).level.rawValue < NSWindow.Level.normal.rawValue)
    }

    @Test
    func backgroundDragBehaviorSetsWhetherTheBackgroundMovesTheWindow() throws {
        #expect(items(of: FloatingApp()).first?.isMovableByBackground == true)
        #expect(items(of: NormalApp()).first?.isMovableByBackground == false)
        #expect(try window(for: FloatingApp()).isMovableByWindowBackground)
        #expect(try !window(for: NormalApp()).isMovableByWindowBackground)
    }

    @Test
    func automaticLeavesTheWindowAsItIs() throws {
        let item = try #require(items(of: AutomaticApp()).first)
        #expect(item.windowLevel == nil)
        #expect(item.isMovableByBackground == nil)

        let window = try window(for: AutomaticApp())
        #expect(window.level == .normal)
        #expect(!window.isMovableByWindowBackground)
    }
}
#endif
