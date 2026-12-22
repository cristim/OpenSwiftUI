//
//  SceneStorageTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
@testable @_spi(Private) import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SceneStorageTests {
    private enum Color: String {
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
        #expect(restored(saved(Color.green, .rawValue(Color.self)), default: Color.red, .rawValue(Color.self)) == .green)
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
}
#endif
