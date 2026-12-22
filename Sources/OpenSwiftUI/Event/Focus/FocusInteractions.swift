//
//  FocusInteractions.swift
//  OpenSwiftUI
//
//  `FocusInteractions` and `EnvironmentValues.isFocused` are ported from
//  OpenSwiftUIProject/OpenSwiftUI, Event/Focus/Focusable.swift at 13a0c971 (MIT).

import OpenSwiftUICore

/// Values describe different focus interactions that a view can support.
@available(OpenSwiftUI_v5_0, *)
public struct FocusInteractions: OptionSet, Sendable {
    /// The view has a primary action that focus can activate. On macOS this
    /// needs keyboard navigation of all controls to be on.
    public static let activate: FocusInteractions = .init(rawValue: 1 << 0)

    /// The view takes keyboard input.
    public static let edit: FocusInteractions = .init(rawValue: 1 << 1)

    @_spi(Private)
    public static let navigate: FocusInteractions = .init(rawValue: 1 << 2)

    /// The interactions commonly expected on the current platform.
    public static var automatic: FocusInteractions { [.activate, .edit] }

    public var rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

private struct IsFocusedKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

@available(OpenSwiftUI_v2_0, *)
extension EnvironmentValues {
    /// Whether the nearest focusable ancestor has focus.
    public internal(set) var isFocused: Bool {
        get { self[IsFocusedKey.self] }
        set { self[IsFocusedKey.self] = newValue }
    }
}
