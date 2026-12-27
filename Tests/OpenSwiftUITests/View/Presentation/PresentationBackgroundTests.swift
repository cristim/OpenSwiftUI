// Copyright (C) 2026 Darling contributors
//
//  PresentationBackgroundTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct PresentationBackgroundTests {
    private let red = AnyShapeStyle(Color.red)
    private let blue = AnyShapeStyle(Color.blue)

    @Test
    func thereIsNoBackgroundByDefault() {
        #expect(PresentationBackgroundKey.defaultValue == nil)
    }

    @Test
    func theModifierWritesThePreference() throws {
        let view: Any = EmptyView().presentationBackground(Color.red)
        let modified = try #require(
            view as? ModifiedContent<EmptyView, _PreferenceWritingModifier<PresentationBackgroundKey>>
        )
        let style = try #require(modified.modifier.value)
        #expect(style.storage == red.storage)
        #expect(style.storage != blue.storage)
    }

    @Test
    func theFirstBackgroundWins() throws {
        var value: AnyShapeStyle? = nil
        PresentationBackgroundKey.reduce(value: &value) { nil }
        #expect(value == nil)
        PresentationBackgroundKey.reduce(value: &value) { red }
        PresentationBackgroundKey.reduce(value: &value) { blue }
        #expect(try #require(value).storage == red.storage)
        PresentationBackgroundKey.reduce(value: &value) { nil }
        #expect(try #require(value).storage == red.storage)
    }
}
