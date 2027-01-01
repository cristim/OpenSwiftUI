//
//  AppKitKeyEventConversions.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: Complete

#if os(macOS)
import AppKit
import OpenSwiftUICore

// MARK: - EventModifiers + NSEvent.ModifierFlags

extension EventModifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        var modifiers: EventModifiers = []
        if flags.contains(.capsLock) {
            modifiers.insert(.capsLock)
        }
        if flags.contains(.shift) {
            modifiers.insert(.shift)
        }
        if flags.contains(.control) {
            modifiers.insert(.control)
        }
        if flags.contains(.option) {
            modifiers.insert(.option)
        }
        if flags.contains(.command) {
            modifiers.insert(.command)
        }
        if flags.contains(.numericPad) {
            modifiers.insert(.numericPad)
        }
        if flags.contains(.function) {
            modifiers.insert(._function)
        }
        self = modifiers
    }
}

// MARK: - NSEvent.ModifierFlags + EventModifiers

extension NSEvent.ModifierFlags {
    /// The modifiers of a menu item's key equivalent.
    init(_ modifiers: EventModifiers) {
        var flags: NSEvent.ModifierFlags = []
        if modifiers.contains(.shift) {
            flags.insert(.shift)
        }
        if modifiers.contains(.control) {
            flags.insert(.control)
        }
        if modifiers.contains(.option) {
            flags.insert(.option)
        }
        if modifiers.contains(.command) {
            flags.insert(.command)
        }
        self = flags
    }
}

// MARK: - KeyPress + NSEvent

extension KeyPress {
    init?(_ event: NSEvent) {
        // GUESS: Shift stays applied, as AppKit leaves it here. What SwiftUI reports with Shift held is not known.
        guard let characters = event.charactersIgnoringModifiers, var character = characters.first else {
            return nil
        }
        // The Delete key and Shift-Tab send other characters than the ones `KeyEquivalent` names.
        switch character {
        case "\u{7f}": character = KeyEquivalent.delete.character
        case "\u{19}": character = KeyEquivalent.tab.character
        default: break
        }
        let phase: Phases = event.type == .keyUp ? .up : event.isARepeat ? .repeat : .down
        self.init(
            phase: phase,
            key: KeyEquivalent(character),
            characters: characters,
            modifiers: EventModifiers(event.modifierFlags)
        )
    }
}

extension KeyPress.Handler {
    func matches(_ press: KeyPress) -> Bool {
        guard phases.contains(press.phase) else { return false }
        return switch subject {
        case let .keys(keys): keys.contains(press.key)
        // GUESS: every scalar of the press has to be in the set.
        case let .characters(set): press.characters.unicodeScalars.allSatisfy(set.contains)
        case .all: true
        }
    }
}

extension [KeyPress.Handler] {
    /// Gives a key event of the focused view to the matching handlers, the innermost first.
    /// True when one of them handled it.
    func handle(_ event: NSEvent) -> Bool {
        guard !isEmpty, let press = KeyPress(event) else { return false }
        // The environment lists the outermost handler first.
        return reversed().contains { $0.matches(press) && $0.action(press) == .handled }
    }
}
#endif
