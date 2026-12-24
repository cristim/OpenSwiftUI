//
//  AccessibilityChildBehavior.swift
//  OpenSwiftUI

@_spi(Private)
import OpenSwiftUICore

/// Defines the behavior for the child elements of the new parent element.
@available(OpenSwiftUI_v1_0, *)
public struct AccessibilityChildBehavior: Hashable {
    private enum Kind: Hashable {
        case ignore
        case contain
        case combine
    }

    private let kind: Kind

    /// Any child accessibility elements become hidden.
    public static let ignore = AccessibilityChildBehavior(kind: .ignore)

    /// Any child accessibility elements become children of the new element.
    public static let contain = AccessibilityChildBehavior(kind: .contain)

    /// Any child accessibility element's properties are merged into the new element.
    public static let combine = AccessibilityChildBehavior(kind: .combine)
}

@available(*, unavailable)
extension AccessibilityChildBehavior: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Creates a new accessibility element with the given behavior for its children.
    nonisolated public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View {
        modifier(AccessibilityAttachmentModifier(
            storage: MutableBox(AccessibilityAttachment()),
            behavior: children
        ))
    }
}

extension AccessibilityAttachment {
    func combined(with children: [AccessibilityAttachment]) -> AccessibilityAttachment {
        var result = self
        // Upstream's defaultCombine joins the identifiers the same way.
        let identifiers = children.compactMap(\.identifier).joined(separator: "-")
        result.identifier = identifier ?? (identifiers.isEmpty ? nil : identifiers)
        result.label = label ?? .joining(children.compactMap(\.label))
        result.hint = hint ?? .joining(children.compactMap(\.hint))
        result.value = value ?? .joining(children.compactMap(\.value))
        var hasDefault = actions.contains { $0.name == nil }
        for child in children {
            // GUESS: an element has one action of each of these kinds, so the first child that has one gives it.
            result.showMenu = result.showMenu ?? child.showMenu
            result.escape = result.escape ?? child.escape
            result.delete = result.delete ?? child.delete
            result.adjust = result.adjust ?? child.adjust
            result.focusRequests += child.focusRequests
            for var action in child.actions {
                // Only one default action: later ones are named after their child.
                if action.name == nil {
                    if !hasDefault {
                        hasDefault = true
                    } else if let label = child.label {
                        action.name = label
                    } else {
                        continue
                    }
                }
                result.actions.append(action)
            }
        }
        return result
    }
}

extension AccessibilityAttachment.Label {
    static func joining(_ labels: [Self]) -> Self? {
        let strings = labels.compactMap { label -> String? in
            if case let .verbatim(string) = label { string } else { nil }
        }
        return strings.isEmpty ? nil : .verbatim(strings.joined(separator: ", "))
    }
}

extension AccessibilityAttachment.Tree {
    /// What a `.combine` parent takes from this merged tree: nothing below an `.ignore`
    /// element, and only the merged result of an inner `.combine` element.
    var combinableAttachments: [AccessibilityAttachment] {
        switch self {
        case .empty:
            return []
        case let .branch(children):
            return children.flatMap(\.combinableAttachments)
        case let .attachment(attachment, child):
            if attachment.isHidden {
                return []
            } else if attachment.behavior == .ignore {
                return [attachment]
            } else if attachment.behavior == .combine {
                return [attachment.combined(with: child.combinableAttachments)]
            }
            return [attachment] + child.combinableAttachments
        }
    }
}
