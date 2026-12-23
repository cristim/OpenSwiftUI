//
//  AccessibilityActionKind.swift
//  OpenSwiftUI

@_spi(Private)
import OpenSwiftUICore

/// The structure that defines the kinds of available accessibility actions.
@available(OpenSwiftUI_v1_0, *)
public struct AccessibilityActionKind: Equatable, Sendable {
    /// The value that represents the default accessibility action.
    public static let `default` = AccessibilityActionKind()
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Adds an accessibility action that assistive technologies can perform.
    nonisolated public func accessibilityAction(
        _ actionKind: AccessibilityActionKind = .default,
        _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(actions: [.init(handler: handler)]))
    }
}

@available(OpenSwiftUI_v2_0, *)
extension View {
    nonisolated public func accessibilityAction(
        named nameKey: LocalizedStringKey,
        _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(actions: [.init(name: .localized(nameKey), handler: handler)]))
    }
}

@available(OpenSwiftUI_v2_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    @_disfavoredOverload
    nonisolated public func accessibilityAction<S: StringProtocol>(
        named name: S,
        _ handler: @escaping () -> Void
    ) -> Self {
        updatingAttachment { $0.actions.append(.init(name: .verbatim(String(name)), handler: handler)) }
    }
}
