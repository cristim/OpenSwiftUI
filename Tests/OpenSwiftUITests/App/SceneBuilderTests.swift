//
//  SceneBuilderTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct SceneBuilderTests {
    @Test
    func sceneBuilderIsAStruct() throws {
        // The kind is part of the mangled name of every member: "V" for a struct, "O" for an enum.
        let name = try #require(_mangledTypeName(SceneBuilder.self))
        #expect(name.hasSuffix("V"))
    }
}
