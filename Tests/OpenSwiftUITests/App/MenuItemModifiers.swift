//
//  MenuItemModifiers.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit

// Darling's headers declare the mask as an integer, Apple's as the option set.
extension NSMenuItem {
    var shortcutModifiers: NSEvent.ModifierFlags {
        Self.flags(keyEquivalentModifierMask)
    }

    private static func flags(_ mask: NSEvent.ModifierFlags) -> NSEvent.ModifierFlags {
        mask
    }

    private static func flags(_ mask: some BinaryInteger) -> NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: UInt(mask))
    }
}
#endif
