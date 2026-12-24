//
//  AccessibilityAdjustableAction.swift
//  OpenSwiftUI

import OpenSwiftUICore

/// The direction in which an assistive technology changes the value of an element.
@available(OpenSwiftUI_v1_0, *)
public enum AccessibilityAdjustmentDirection: Sendable {
    case increment
    case decrement
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Adds an action that changes the value of this view by one step.
    nonisolated public func accessibilityAdjustableAction(
        _ handler: @escaping (AccessibilityAdjustmentDirection) -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(adjust: handler))
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    /// Adds an action that changes the value of this view by one step.
    nonisolated public func accessibilityAdjustableAction(
        _ handler: @escaping (AccessibilityAdjustmentDirection) -> Void
    ) -> Self {
        updatingAttachment { $0.adjust = handler }
    }
}
