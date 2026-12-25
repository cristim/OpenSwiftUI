//
//  AnyTextStorageDebugDescriptionTests.swift
//  OpenSwiftUICoreTests

import OpenSwiftUICore
import Testing

struct AnyTextStorageDebugDescriptionTests {
    @Test
    func debugDescriptionDoesNotRecurse() {
        let text = Text("Search fonts")
        let reflected = String(reflecting: text)
        #expect(reflected.contains("LocalizedTextStorage"))
        #expect(reflected.contains("ObjectIdentifier("))
        #expect(reflected.contains(#""Search fonts""#))
    }
}
