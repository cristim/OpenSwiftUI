//
//  SceneStorageTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Foundation
@testable @_spi(Private) import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SceneStorageTests {
    private enum Paint: String {
        case red, green
    }

    private struct Point: Codable, Equatable {
        var x: Int
    }

    private struct Layout {
        var key: String
        var domain: String?
        var value: Bool
        var location: AnyLocation<Bool>?
        var transformBox: AnyObject
    }

    @Test
    func layoutMatchesTheFiveStoredProperties() {
        typealias Storage = SceneStorage<Bool>
        #expect(MemoryLayout<Storage>.size == MemoryLayout<Layout>.size)
        #expect(MemoryLayout<Storage>.offset(of: \Storage._key) == MemoryLayout<Layout>.offset(of: \Layout.key))
        #expect(MemoryLayout<Storage>.offset(of: \Storage._domain) == MemoryLayout<Layout>.offset(of: \Layout.domain))
        #expect(MemoryLayout<Storage>.offset(of: \Storage._value) == MemoryLayout<Layout>.offset(of: \Layout.value))
        #expect(MemoryLayout<Storage>.offset(of: \Storage._location) == MemoryLayout<Layout>.offset(of: \Layout.location))
        #expect(MemoryLayout<Storage>.offset(of: \Storage._transformBox) == MemoryLayout<Layout>.offset(of: \Layout.transformBox))
    }

    private func saved<Value>(_ value: Value, _ box: SceneStorageTransformBox) -> [AnyHashable: Any] {
        let values = SceneStorageValues()
        _ = values.location(forKey: "key", defaultValue: value, transformBox: box)
        return values.restoredValue()
    }

    private func restored<Value>(_ values: [AnyHashable: Any], default value: Value, _ box: SceneStorageTransformBox) -> Value {
        SceneStorageValues(values).location(forKey: "key", defaultValue: value, transformBox: box).get()
    }

    @Test
    func savedValuesReplaceTheDefault() {
        #expect(restored(saved(true, .propertyList), default: false, .propertyList))
        #expect(restored(saved(3, .propertyList), default: 0, .propertyList) == 3)
        #expect(restored(saved("a", .propertyList), default: "", .propertyList) == "a")
        #expect(restored(saved(Paint.green, .rawValue(Paint.self)), default: Paint.red, .rawValue(Paint.self)) == .green)
        #expect(restored(saved(Point(x: 2), .json(Point.self)), default: Point(x: 0), .json(Point.self)) == Point(x: 2))
        let none = saved(Int?.none, .json(Int?.self))
        #expect(restored(none, default: Int?.some(1), .json(Int?.self)) == nil)
    }

    @Test
    func aSavedValueOfAnotherTypeGivesTheDefault() {
        #expect(restored(["key": "5"], default: 7, .propertyList) == 7)
    }

    @Test
    func unusedSavedValuesAreKept() {
        let values = SceneStorageValues(["other": 1])
        #expect(values.restoredValue()["other"] as? Int == 1)
    }

    @Test
    func oneKeyHasOneLocation() {
        let values = SceneStorageValues()
        let first = values.location(forKey: "key", defaultValue: 0, transformBox: .propertyList)
        first.set(4, transaction: Transaction())
        let second = values.location(forKey: "key", defaultValue: 0, transformBox: .propertyList)
        #expect(first === second)
        #expect(second.get() == 4)
        #expect(values.restoredValue()["key"] as? Int == 4)
    }

    private struct WindowApp: App {
        var body: some Scene {
            Window("Fonts", id: "main") { EmptyView() }
        }
    }

    private struct PrivateRoot {}

    /// What the body of the last window saw.
    private final class Probe {
        var first: Binding<Int>?
        var second: Binding<Int>?
        weak var values: SceneStorageValues?
    }

    private struct ProbeView: View {
        let probe: Probe
        @SceneStorage("count") private var first = 0
        @SceneStorage("count") private var second = 0
        @Environment(\.sceneStorageValues) private var values

        var body: some View {
            probe.first = $first
            probe.second = $second
            probe.values = values
            return Color.clear.frame(width: 10, height: 10)
        }
    }

    private let suite = "SceneStorageTests.\(UUID().uuidString)"

    private func defaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: suite))
    }

    private func makeController() throws -> AppWindowsController {
        let graph = AppGraph(app: WindowApp())
        graph.instantiate()
        return AppWindowsController(graph: graph, defaults: try defaults())
    }

    private func savedCount() -> Int? {
        UserDefaults(suiteName: suite)?.dictionary(forKey: "SceneStorage.id.main")?["count"] as? Int
    }

    private func present(_ controller: AppWindowsController, value: AnyHashable? = nil) -> (Probe, NSWindow?) {
        let probe = Probe()
        let item = SceneList.Item(
            value: .singleWindow(WindowSceneConfiguration(
                attributes: SingleWindowConfigurationAttributes(),
                mainContent: AnyView(ProbeView(probe: probe))
            )),
            id: .string("main"),
            version: .init(),
            environment: .init()
        )
        let windows = Set(NSApplication.shared.windows)
        Update.ensure {
            controller.present(item, value: value)
        }
        return (probe, NSApplication.shared.windows.first { !windows.contains($0) })
    }

    @Test
    func keysDoNotDependOnTypeNames() {
        let id = SceneID.type(PrivateRoot.self, 0)
        let item = SceneList.Item(value: .settings(AnyView(EmptyView())), id: id, version: .init(), environment: .init())
        let other = SceneList.Item(value: item.value, id: .string("other"), version: .init(), environment: .init())
        #expect(SceneStorageStore.key(for: id, in: [other, item]) == "SceneStorage.position.1")
        #expect(SceneStorageStore.key(for: .string("0"), in: [item]) == "SceneStorage.id.0")
    }

    @Test
    func quittingSavesAndTheNextLaunchRestores() throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let controller = try makeController()
        let (probe, window) = present(controller)
        try #require(probe.first).wrappedValue = 5
        #expect(probe.second?.wrappedValue == 5)
        controller.sceneStorageStore.terminate()
        window?.close()
        #expect(savedCount() == 5)
        withExtendedLifetime(controller) {}
        let next = try makeController()
        let (restored, restoredWindow) = present(next)
        #expect(restored.first?.wrappedValue == 5)
        restoredWindow?.close()
        withExtendedLifetime(next) {}
    }

    @Test
    func closingTheStoredWindowDeletesItsValues() throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        try defaults().set(["count": 3], forKey: "SceneStorage.id.main")
        let controller = try makeController()
        let (probe, window) = present(controller)
        let (other, otherWindow) = present(controller)
        #expect(probe.first?.wrappedValue == 3)
        #expect(other.first?.wrappedValue == 0)
        try #require(other.first).wrappedValue = 9
        #expect(probe.first?.wrappedValue == 3)
        try #require(window).close()
        #expect(savedCount() == nil)
        otherWindow?.close()
        controller.sceneStorageStore.terminate()
        #expect(savedCount() == nil)
    }

    // Blocks already queued on the main queue run before this returns.
    private func drainMainQueue() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    // The change is committed by a run loop observer and seen by the next view update.
    private func update(_ window: NSWindow) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        window.contentView?.layoutSubtreeIfNeeded()
    }

    @Test
    func aChangeIsSavedBeforeQuitting() async throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let controller = try makeController()
        let (probe, presented) = present(controller)
        let window = try #require(presented)
        try #require(probe.first).wrappedValue = 5
        let end = Date().addingTimeInterval(3)
        while savedCount() != 5 && Date() < end {
            update(window)
            await drainMainQueue()
        }
        #expect(savedCount() == 5)
        window.close()
        withExtendedLifetime(controller) {}
    }

    @Test
    func aLaterWindowTakesTheSavedPlaceOfAClosedOne() throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let controller = try makeController()
        let (_, first) = present(controller)
        let (_, second) = present(controller)
        try #require(first).close()
        let (probe, third) = present(controller)
        try #require(probe.first).wrappedValue = 7
        controller.sceneStorageStore.terminate()
        #expect(savedCount() == 7)
        second?.close()
        third?.close()
        withExtendedLifetime(controller) {}
    }

    @Test
    func aSceneWithoutStorageSavesNothing() throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let store = SceneStorageStore(defaults: try defaults())
        _ = store.values(forKey: "SceneStorage.id.main")
        store.terminate()
        #expect(try defaults().object(forKey: "SceneStorage.id.main") == nil)
    }

    @Test
    func aPresentedWindowKeepsItsValuesInMemory() throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let controller = try makeController()
        let (probe, window) = present(controller, value: 1)
        // Nothing but the controller keeps the values alive.
        #expect(probe.values != nil)
        try #require(probe.first).wrappedValue = 5
        controller.sceneStorageStore.terminate()
        #expect(savedCount() == nil)
        window?.close()
        withExtendedLifetime(controller) {}
    }
}
#endif
