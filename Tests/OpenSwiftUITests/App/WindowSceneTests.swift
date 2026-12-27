//
//  WindowSceneTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct WindowSceneTests {
    private struct WindowApp: App {
        var body: some Scene {
            Window("Fonts", id: "fonts") { EmptyView() }
        }
    }

    private struct TextTitleApp: App {
        var body: some Scene {
            Window(Text(verbatim: "Info"), id: "info") { EmptyView() }
        }
    }

    private func item(_ id: String, _ value: SceneList.Item.Value) -> SceneList.Item {
        SceneList.Item(value: value, id: .string(id), version: .init(), environment: .init())
    }

    private var window: SceneList.Item.Value {
        .singleWindow(WindowSceneConfiguration(
            attributes: SingleWindowConfigurationAttributes(),
            mainContent: AnyView(EmptyView())
        ))
    }

    private func title(of app: some App, id: String) throws -> Text? {
        let graph = AppGraph(app: app)
        graph.instantiate()
        let items = graph.rootSceneList?.items ?? []
        #expect(items.count == 1)
        let item = try #require(items.first)
        #expect(item.id == .string(id))
        guard case let .singleWindow(configuration) = item.value else {
            Issue.record("Expected a single window")
            return nil
        }
        return configuration.title
    }

    @Test
    func windowSceneDeclaresOneTitledItem() throws {
        // A literal title is a localization key, not a verbatim string.
        #expect(try title(of: WindowApp(), id: "fonts") == Text("Fonts" as LocalizedStringKey))
        #expect(try title(of: TextTitleApp(), id: "info") == Text(verbatim: "Info"))
    }

    @Test
    func openWindowFindsAWindowScene() {
        let list = SceneList(items: [item("fonts", window)])
        #expect(list.windowScene(id: "fonts")?.id == .string("fonts"))
        #expect(list.windowGroup(id: "fonts", presenting: Int.self)?.id == nil)
    }

    @Test
    func primaryItemSkipsSettings() {
        let settings = item("settings", .settings(AnyView(EmptyView())))
        let list = SceneList(items: [settings, item("fonts", window)])
        #expect(list.primaryItem?.id == .string("fonts"))
        #expect(SceneList(items: [settings]).primaryItem?.id == nil)
    }

    private final class EnvironmentProbe {
        var scenePhase: ScenePhase?
        var redactionReasons: RedactionReasons?
        weak var sceneBridge: SceneBridge?
        var seenWindows: [NSWindow?] = []
    }

    private struct EnvironmentReaderView: View {
        @Environment(\.scenePhase) private var scenePhase
        @Environment(\.redactionReasons) private var redactionReasons
        @Environment(SceneBridge.environmentStore) private var sceneBridge
        let probe: EnvironmentProbe

        var body: some View {
            probe.scenePhase = scenePhase
            probe.redactionReasons = redactionReasons
            probe.sceneBridge = sceneBridge
            probe.seenWindows.append(sceneBridge?.window)
            return EmptyView()
        }
    }

    private struct ProbedWindowApp: App {
        let probe: EnvironmentProbe

        init() {
            self.init(probe: EnvironmentProbe())
        }

        init(probe: EnvironmentProbe) {
            self.probe = probe
        }

        var body: some Scene {
            Window("Fonts", id: "fonts") {
                EnvironmentReaderView(probe: probe)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func presentedWindowReceivesActiveScenePhaseAndSceneBridge() throws {
        _ = NSApplication.shared
        let probe = EnvironmentProbe()
        let graph = AppGraph(app: ProbedWindowApp(probe: probe))
        graph.instantiate()
        let controller = AppWindowsController(graph: graph)
        let before = Set(NSApplication.shared.windows.map(ObjectIdentifier.init))
        let item = try #require(graph.rootSceneList?.primaryItem)
        Update.ensure { controller.present(item) }
        let window = try #require(
            NSApplication.shared.windows.first { !before.contains(ObjectIdentifier($0)) }
        )
        defer { window.close() }

        window.contentView?.layoutSubtreeIfNeeded()
        #expect(probe.scenePhase == .active)
        #expect(probe.redactionReasons == [])
        #expect(probe.sceneBridge?.window === window)
        #expect(!probe.seenWindows.isEmpty)
        #expect(probe.seenWindows.first.flatMap { $0 } === window)
    }
}
#endif
