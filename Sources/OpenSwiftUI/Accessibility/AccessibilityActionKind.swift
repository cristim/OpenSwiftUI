//
//  AccessibilityActionKind.swift
//  OpenSwiftUI

@_spi(Private)
import OpenSwiftUICore

/// The structure that defines the kinds of available accessibility actions.
@available(OpenSwiftUI_v1_0, *)
public struct AccessibilityActionKind: Equatable, Sendable {
    private enum Kind: Equatable, Sendable {
        case `default`
        case showMenu
        case escape
        case delete
        case named(Text)
    }

    private let kind: Kind

    /// The value that represents the default accessibility action.
    public static let `default` = AccessibilityActionKind(kind: .default)

    /// The action that shows the menu of the element.
    public static let showMenu = AccessibilityActionKind(kind: .showMenu)

    /// The action that dismisses the element.
    public static let escape = AccessibilityActionKind(kind: .escape)

    /// The action that deletes the element.
    public static let delete = AccessibilityActionKind(kind: .delete)

    private init(kind: Kind) {
        self.kind = kind
    }

    /// An action that assistive technologies offer under this name.
    public init(named name: Text) {
        kind = .named(name)
    }

    func add(_ handler: @escaping () -> Void, to attachment: inout AccessibilityAttachment) {
        switch kind {
        case .default:
            attachment.actions.removeAll { $0.name == nil }
            attachment.actions.append(.init(handler: handler))
        case .showMenu:
            attachment.showMenu = handler
        case .escape:
            attachment.escape = handler
        case .delete:
            attachment.delete = handler
        case let .named(name):
            attachment.addNamedAction(.text(name), handler: handler)
        }
    }
}

extension AccessibilityAttachment {
    // GUESS: the action attached last is listed first, as when separate attachments are merged.
    fileprivate mutating func addNamedAction(_ name: Label, handler: @escaping () -> Void) {
        actions.insert(.init(name: name, handler: handler), at: 0)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Adds an accessibility action that assistive technologies can perform.
    nonisolated public func accessibilityAction(
        _ actionKind: AccessibilityActionKind = .default,
        _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        var attachment = AccessibilityAttachment()
        actionKind.add(handler, to: &attachment)
        return attaching(attachment)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    /// Adds an accessibility action that assistive technologies can perform.
    nonisolated public func accessibilityAction(
        _ actionKind: AccessibilityActionKind = .default,
        _ handler: @escaping () -> Void
    ) -> Self {
        updatingAttachment { actionKind.add(handler, to: &$0) }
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
        updatingAttachment { $0.addNamedAction(.verbatim(String(name)), handler: handler) }
    }
}
