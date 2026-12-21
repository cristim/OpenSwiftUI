//
//  OpenWindowSceneResolutionTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct OpenWindowSceneResolutionTests {
    private func windowGroup(_ id: String, presenting type: Any.Type? = nil) -> SceneList.Item {
        SceneList.Item(
            value: .windowGroup(WindowSceneConfiguration(
                attributes: WindowGroupConfigurationAttributes(),
                mainContent: AnyView(EmptyView()),
                presentationDataType: type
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

    @Test
    func findsTheGroupThatPresentsTheType() {
        let list = SceneList(items: [windowGroup("doc", presenting: Int.self)])
        #expect(list.windowGroup(id: "doc", presenting: Int.self)?.id == .string("doc"))
    }

    @Test
    func findsNothingForAnotherType() {
        let list = SceneList(items: [windowGroup("doc", presenting: Int.self)])
        #expect(list.windowGroup(id: "doc", presenting: String.self)?.id == nil)
    }

    @Test
    func findsNothingForAGroupWithoutAValue() {
        let list = SceneList(items: [windowGroup("tool")])
        #expect(list.windowGroup(id: "tool", presenting: Int.self)?.id == nil)
    }

    @Test
    func tellsGroupsOfOneTypeApartByID() {
        let list = SceneList(items: [
            windowGroup("doc", presenting: Int.self),
            windowGroup("other", presenting: Int.self),
        ])
        #expect(list.windowGroup(id: "other", presenting: Int.self)?.id == .string("other"))
    }
}
