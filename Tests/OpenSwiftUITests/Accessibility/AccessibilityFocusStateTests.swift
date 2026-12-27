//
//  AccessibilityFocusStateTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct AccessibilityFocusStateTests {
    // Clients store and copy the type inline, so its stored properties are binary interface.
    @Test
    func storedProperties() {
        let types = Mirror(reflecting: AccessibilityFocusState<Bool>()).children.map { ObjectIdentifier(type(of: $0.value)) }
        #expect(types == [
            ObjectIdentifier(AccessibilityTechnologies?.self),
            ObjectIdentifier(Bool.self),
            ObjectIdentifier(AnyLocation<Bool>?.self),
            ObjectIdentifier(Bool.self),
        ])
    }
}
