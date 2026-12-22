//
//  ControlSizingBehavior.swift
//  OpenSwiftUICore

// MARK: - ControlSizingBehavior_v0

/// How a control chooses its size.
@available(OpenSwiftUI_v1_0, *)
public struct ControlSizingBehavior_v0: Equatable {
    public static let flexible = ControlSizingBehavior_v0()
}

// MARK: - View + _controlSizingBehavior

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Accepts a sizing behavior for controls. Their sizes do not change yet.
    nonisolated public func _controlSizingBehavior(_ behavior: ControlSizingBehavior_v0) -> some View {
        self
    }
}
