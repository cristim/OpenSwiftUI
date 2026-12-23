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
        #expect(ListItemTint.fixed(.red).effect == .fixed(.red))
        #expect(ListItemTint.preferred(.blue).effect == .preferred(.blue))
        #expect(ListItemTint.monochrome.effect == .monochrome)
        #expect(ListItemTintTraitKey.defaultValue == nil)
    }

    @Test
    func listItemTintWritesTrait() throws {
        let preferred = Text("Row").listItemTint(.preferred(.green))
        let preferredModifier = try #require(
            preferred as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(preferredModifier.modifier.value?.effect == .preferred(.green))

        let colorView = Text("Row").listItemTint(.orange)
        let colorModifier = try #require(
            colorView as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(colorModifier.modifier.value?.effect == .fixed(.orange))

        let clearedView = Text("Row").listItemTint(nil as ListItemTint?)
        let clearedModifier = try #require(
            clearedView as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(clearedModifier.modifier.value == nil)
    }
}
