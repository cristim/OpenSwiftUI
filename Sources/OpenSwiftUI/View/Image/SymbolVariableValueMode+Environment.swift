//
//  SymbolVariableValueMode+Environment.swift
//  OpenSwiftUI

public import OpenSwiftUICore

// MARK: - EnvironmentValues + symbolVariableValueMode

@available(OpenSwiftUI_v7_0, *)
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
