//
//  WindowResizabilityTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct WindowResizabilityTests {
    private struct ResizabilityApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowResizability(.contentSize)
            WindowGroup { EmptyView() }
        }
    }

    private struct ExplicitApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .windowResizability(.contentMinSize)
            WindowGroup { EmptyView() }
                .windowResizability(.automatic)
        }
    }

    private static let cases: [(WindowResizabilityRole, Bool, Bool)] = [
        (.automatic, false, false),
        (.automatic, true, true),
        (.contentSize, false, true),
        (.contentMinSize, true, false),
    ]

    @Test
    func modifierAppliesOnlyToItsScene() {
        let graph = AppGraph(app: ResizabilityApp())
        graph.instantiate()
        let items = graph.rootSceneList?.items ?? []
        #expect(items.map(\.resizability) == [.contentSize, .automatic])
    }

    @Test
    func modifierSetsTheChosenRole() {
        let graph = AppGraph(app: ExplicitApp())
        graph.instantiate()
        let items = graph.rootSceneList?.items ?? []
        #expect(items.map(\.resizability) == [.contentMinSize, .automatic])
    }

    @Test(arguments: cases)
    func contentLimitsTheMaximumOnlyForContentSize(
        role: WindowResizabilityRole,
        isSettings: Bool,
        limitsMaximum: Bool
    ) {
        var item = SceneList.Item(
            value: isSettings ? .settings(AnyView(EmptyView())) : .windowGroup(WindowSceneConfiguration(
                attributes: WindowGroupConfigurationAttributes(),
                mainContent: AnyView(EmptyView())
            )),
            id: .string("scene"),
            version: .init(),
            environment: .init()
        )
        item.resizability = role
        #expect(item.sizingOptions == (limitsMaximum ? [.minSize, .maxSize] : .minSize))
    }
}
#endif
