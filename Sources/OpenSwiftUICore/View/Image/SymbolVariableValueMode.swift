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
