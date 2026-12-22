//
//  SymbolVariableValueMode.swift
//  OpenSwiftUICore

// MARK: - SymbolVariableValueMode

/// The way a symbol shows its variable value.
///
/// Symbols are currently always rendered as with ``color``.
@available(OpenSwiftUI_v7_0, *)
public struct SymbolVariableValueMode: Equatable, Sendable {
    private var draws: Bool

    /// Shows the value by changing the opacity of the symbol's layers.
    public static let color = SymbolVariableValueMode(draws: false)

    /// Shows the value by drawing part of the symbol's strokes.
    public static let draw = SymbolVariableValueMode(draws: true)
}

// MARK: - EnvironmentValues + symbolVariableValueMode

private struct SymbolVariableValueModeKey: EnvironmentKey {
    static let defaultValue: SymbolVariableValueMode? = nil
}

@available(OpenSwiftUI_v7_0, *)
extension EnvironmentValues {
    /// The mode for symbols with a variable value, or `nil` to pick it automatically.
    public var symbolVariableValueMode: SymbolVariableValueMode? {
        get { self[SymbolVariableValueModeKey.self] }
        set { self[SymbolVariableValueModeKey.self] = newValue }
    }
}
