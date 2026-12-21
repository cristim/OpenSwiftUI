//
//  OpenWindowSceneResolutionTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct OpenWindowSceneResolutionTests {
    private func windowGroup(_ id: String) -> SceneList.Item {
        SceneList.Item(
            value: .windowGroup(WindowSceneConfiguration(
                attributes: WindowGroupConfigurationAttributes(),
                mainContent: AnyView(EmptyView())
            )),
            id: .string(id),
            version: .init(),
            environment: .init()
        )
    }

    @Test
    func findsTheWindowGroupWithTheID() {
        let list = SceneList(items: [windowGroup("tool"), windowGroup("doc")])
        #expect(list.windowGroup(id: "doc")?.id == .string("doc"))
    }

    @Test
    func findsNothingForAnUnknownID() {
        let list = SceneList(items: [windowGroup("tool")])
        #expect(list.windowGroup(id: "nope")?.id == nil)
    }

    @Test
    func ignoresScenesThatAreNotWindowGroups() {
        var settings = windowGroup("settings")
        settings.value = .settings(AnyView(EmptyView()))
        let list = SceneList(items: [settings])
        #expect(list.windowGroup(id: "settings")?.id == nil)
    }
}
