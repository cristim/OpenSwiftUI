//
//  ListItemTintTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

@MainActor
struct ListItemTintTests {
    @Test
    func factoriesAndTraitDefault() {
        #expect(ListItemTint.fixed(.red).storage == .fixed(.red))
        #expect(ListItemTint.preferred(.blue).storage == .preferred(.blue))
        #expect(ListItemTint.monochrome.storage == .monochrome)
        #expect(ListItemTintTraitKey.defaultValue == nil)
    }

    @Test
    func listItemTintWritesTrait() throws {
        let preferred = Text("Row").listItemTint(.preferred(.green))
        let preferredModifier = try #require(
            preferred as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(preferredModifier.modifier.value?.storage == .preferred(.green))

        let colorView = Text("Row").listItemTint(.orange)
        let colorModifier = try #require(
            colorView as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(colorModifier.modifier.value?.storage == .fixed(.orange))

        let clearedView = Text("Row").listItemTint(nil as ListItemTint?)
        let clearedModifier = try #require(
            clearedView as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(clearedModifier.modifier.value == nil)
    }
}
