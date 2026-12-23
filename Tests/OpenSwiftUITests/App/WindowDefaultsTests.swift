//
//  WindowDefaultsTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct WindowDefaultsTests {
    private struct PlainApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
        }
    }

    private struct SizeApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .defaultSize(CGSize(width: 600, height: 400))
        }
    }

    private struct PositionedApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .defaultSize(width: 320, height: 240)
                .defaultPosition(.bottomTrailing)
            WindowGroup(id: "other", for: Int.self) { _ in EmptyView() }
        }
    }

    private func items(of app: some App) -> [SceneList.Item] {
        let graph = AppGraph(app: app)
        graph.instantiate()
        return graph.rootSceneList?.items ?? []
    }

    @Test
    func sceneWithoutModifiersHasNoDefaults() {
        let items = items(of: PlainApp())
        #expect(items.count == 1)
        #expect(items.first?.defaultSize == nil)
        #expect(items.first?.defaultPosition == nil)
    }

    @Test
    func defaultSizeSetsTheSceneSize() {
        let items = items(of: SizeApp())
        #expect(items.first?.defaultSize == CGSize(width: 600, height: 400))
        #expect(items.first?.defaultPosition == nil)
    }

    @Test
    func modifiersApplyOnlyToTheirScene() {
        let items = items(of: PositionedApp())
        #expect(items.count == 2)
        #expect(items.first?.defaultSize == CGSize(width: 320, height: 240))
        #expect(items.first?.defaultPosition == .bottomTrailing)
        #expect(items.last?.defaultSize == nil)
        #expect(items.last?.defaultPosition == nil)
    }

    private static let atZero = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private static let offset = CGRect(x: 1000, y: 50, width: 1000, height: 800)

    private static let cascades: [(CGRect, CGSize, CGRect, CGPoint)] = [
        (CGRect(x: 100, y: 100, width: 300, height: 200), CGSize(width: 300, height: 200), atZero, CGPoint(x: 120, y: 280)),
        (CGRect(x: 700, y: 100, width: 300, height: 200), CGSize(width: 300, height: 200), atZero, CGPoint(x: 0, y: 800)),
        (CGRect(x: 100, y: 0, width: 300, height: 200), CGSize(width: 300, height: 200), atZero, CGPoint(x: 0, y: 800)),
        (CGRect(x: 1100, y: 200, width: 300, height: 200), CGSize(width: 400, height: 150), offset, CGPoint(x: 1120, y: 380)),
        (CGRect(x: 1600, y: 200, width: 300, height: 200), CGSize(width: 500, height: 200), offset, CGPoint(x: 1000, y: 850)),
    ]

    @Test(arguments: cascades)
    func nextWindowCascadesWhileItFits(previous: CGRect, size: CGSize, visibleFrame: CGRect, expected: CGPoint) {
        let topLeft = WindowController<EmptyView>.cascadedTopLeft(after: previous, size: size, in: visibleFrame)
        #expect(topLeft == expected)
    }
}
#endif
