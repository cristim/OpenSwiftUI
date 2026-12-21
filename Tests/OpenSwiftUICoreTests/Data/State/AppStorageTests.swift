//
//  AppStorageTests.swift
//  OpenSwiftUICoreTests

import Foundation
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct AppStorageTests {
    private enum Choice: String {
        case first
        case second
    }

    private func withStore(_ body: (UserDefaults) throws -> Void) throws {
        let name = "AppStorageTests.\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        try body(store)
    }

    @Test
    func double() throws {
        try withStore { store in
            let storage = AppStorage(wrappedValue: 1.5, "key", store: store)
            #expect(storage.wrappedValue == 1.5)
            store.set(2.5, forKey: "key")
            #expect(storage.wrappedValue == 2.5)
            storage.wrappedValue = 3.5
            #expect(store.object(forKey: "key") as? Double == 3.5)
        }
    }

    @Test
    func int() throws {
        try withStore { store in
            let storage = AppStorage(wrappedValue: 1, "key", store: store)
            #expect(storage.wrappedValue == 1)
            store.set(2, forKey: "key")
            #expect(storage.wrappedValue == 2)
            storage.wrappedValue = 3
            #expect(store.object(forKey: "key") as? Int == 3)
        }
    }

    @Test
    func string() throws {
        try withStore { store in
            let storage = AppStorage(wrappedValue: "default", "key", store: store)
            #expect(storage.wrappedValue == "default")
            store.set("stored", forKey: "key")
            #expect(storage.wrappedValue == "stored")
            storage.wrappedValue = "written"
            #expect(store.object(forKey: "key") as? String == "written")
        }
    }

    @Test
    func stringRawValue() throws {
        try withStore { store in
            let storage = AppStorage(wrappedValue: Choice.first, "key", store: store)
            #expect(storage.wrappedValue == .first)
            store.set("second", forKey: "key")
            #expect(storage.wrappedValue == .second)
            store.set("unknown", forKey: "key")
            #expect(storage.wrappedValue == .first)
            storage.wrappedValue = .second
            #expect(store.object(forKey: "key") as? String == "second")
        }
    }
}
