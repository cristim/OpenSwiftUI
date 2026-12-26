//
//  WindowGroupLazyContentTests.swift
//  OpenSwiftUITests

import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct WindowGroupLazyContentTests {
    private static var contentCalls = 0

    private struct LazyApp: App {
        var body: some Scene {
            WindowGroup(id: "lazy", title: Text("Probe"), lazyContent: { () -> EmptyView in
                WindowGroupLazyContentTests.contentCalls += 1
                return EmptyView()
            })
        }
    }

    @Test
    func contentIsNotMadeWithTheScene() throws {
        Self.contentCalls = 0
        let graph = AppGraph(app: LazyApp())
        graph.instantiate()
        let item = try #require(graph.rootSceneList?.items.first)

        #expect(Self.contentCalls == 0)
        #expect(item.id == .string("lazy"))
        guard case let .windowGroup(configuration) = item.value else {
            Issue.record("not a window group")
            return
        }
        #expect(configuration.title != nil)
    }
}
