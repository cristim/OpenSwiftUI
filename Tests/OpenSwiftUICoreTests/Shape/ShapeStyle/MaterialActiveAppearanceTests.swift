// Copyright (C) 2026 Darling contributors
//
//  MaterialActiveAppearanceTests.swift
//  OpenSwiftUICoreTests

@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct MaterialActiveAppearanceTests {
    @Test
    func theAppearancesDiffer() {
        #expect(MaterialActiveAppearance.active != .automatic)
    }

    @Test
    func theEnvironmentIsAutomaticUntilItIsSet() {
        var environment = EnvironmentValues()
        #expect(environment.materialActiveAppearance == .automatic)
        environment.materialActiveAppearance = .active
        #expect(environment.materialActiveAppearance == .active)
        environment.materialActiveAppearance = .automatic
        #expect(environment.materialActiveAppearance == .automatic)
    }

    @Test
    func theModifierWritesTheEnvironment() throws {
        let view: Any = Color.red.materialActiveAppearance(.active)
        let modified = try #require(
            view as? ModifiedContent<Color, _EnvironmentKeyWritingModifier<MaterialActiveAppearance>>
        )
        #expect(modified.modifier.value == .active)
        #expect(modified.modifier.keyPath == \EnvironmentValues.materialActiveAppearance)
    }
}
