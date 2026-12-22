//
//  ValueActionSceneModifierTests.swift
//  OpenSwiftUITests

import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct ValueActionSceneModifierTests {
    private struct DeprecatedOnChangeApp: App {
        @State private var flag = false

        var body: some Scene {
            WindowGroup {
                EmptyView()
            }
            .onChange(of: flag) { _ in }
        }
    }

    private struct InitialOnChangeApp: App {
        @State private var flag = false

        var body: some Scene {
            WindowGroup {
                EmptyView()
            }
            .onChange(of: flag, initial: true) { _, _ in }
        }
    }

    @Test
    func deprecatedOnChangeInstantiatesInAppGraph() {
        let graph = AppGraph(app: DeprecatedOnChangeApp())
        graph.instantiate()
        #expect(graph.rootSceneList?.items.count == 1)
    }

    @Test
    func initialOnChangeInstantiatesInAppGraph() {
        let graph = AppGraph(app: InitialOnChangeApp())
        graph.instantiate()
        #expect(graph.rootSceneList?.items.count == 1)
    }
}
