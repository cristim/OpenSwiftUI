//
//  AccessibilityLabeledContent.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: 28161D0154DF546094400EFEC8044F4B (SwiftUI)

import OpenAttributeGraphShims
@_spi(Private)
import OpenSwiftUICore

// MARK: - AccessibilityLabeledContentModifier

protocol AccessibilityLabeledContentModifier: MultiViewModifier, PrimitiveViewModifier {
    var presentation: AccessibilityLabeledContentPresentation? {
        get
        set
    }

    func _makePresentation(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs
    ) -> Attribute<AccessibilityLabeledContentPresentation>
}

// MARK: - AccessibilityLabeledContentPresentation

enum AccessibilityLabeledContentPresentation {
    case standard
    case merged
}

// MARK: - AccessibilityCombinedLabeledContent

struct AccessibilityCombinedLabeledContent: ViewInputBoolFlag {}

extension View {
    func accessibilityLabeledContent() -> some View {
        input(AccessibilityCombinedLabeledContent.self)
    }
}

// MARK: - AccessibilityLabeledContentContentModifier [WIP]

struct AccessibilityLabeledContentContentModifier<Label>: AccessibilityLabeledContentModifier where Label: View {
    private struct Attachment: StatefulRule {
        // @OptionalAttribute var labelChild: AccessibilityAttachment.Tree?
        @Attribute var presentation: AccessibilityLabeledContentPresentation?

        typealias Value = AccessibilityAttachmentModifier

        func updateValue() {
            _openSwiftUIUnimplementedFailure()
        }
    }

    private struct LabelChild: Rule {
        @Attribute var label: Label

        var value: some View {
            _openSwiftUIUnimplementedFailure()
        }
    }

    var label: Label

    var presentation: AccessibilityLabeledContentPresentation?

    static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        _openSwiftUIUnimplementedWarning()
        return body(_Graph(), inputs)
    }

    func _makePresentation(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs
    ) -> Attribute<AccessibilityLabeledContentPresentation> {
        _openSwiftUIUnimplementedFailure()
    }
}

// MARK: - AccessibilityLabeledContentLabelModifier [WIP]

struct AccessibilityLabeledContentLabelModifier: AccessibilityLabeledContentModifier {
    private struct Attachment: Rule {
        @Attribute var presentation: AccessibilityLabeledContentPresentation

        var value: AccessibilityAttachmentModifier {
            _openSwiftUIUnimplementedFailure()
        }
    }

    var presentation: AccessibilityLabeledContentPresentation?

    static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        _openSwiftUIUnimplementedWarning()
        return body(_Graph(), inputs)
    }

    func _makePresentation(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs
    ) -> Attribute<AccessibilityLabeledContentPresentation> {
        _openSwiftUIUnimplementedFailure()
    }
}

// MARK: - ResolvedPresentation [WIP]

struct ResolvedPresentation: Rule {
    @Attribute var explicit: AccessibilityLabeledContentPresentation?

    @Attribute var labelsVisibility: Visibility

    var value: AccessibilityLabeledContentPresentation {
        _openSwiftUIUnimplementedFailure()
    }
}

// FIXME
class AnyAccessibilityViewModifier {}

// FIXME
struct AccessibilityChildBehavior {
    var modifier: AnyAccessibilityViewModifier
}

public struct AccessibilityAttachmentModifier: PrimitiveViewModifier, MultiViewModifier {
    var storage: MutableBox<AccessibilityAttachment>

    let behavior: AccessibilityChildBehavior?

    nonisolated public static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var outputs = body(_Graph(), inputs)
        outputs.preferences.makePreferenceTransformer(
            inputs: inputs.preferences,
            key: AccessibilityAttachment.Key.self,
            transform: Attribute(AttachmentPreference(
                modifier: modifier.value,
                environment: inputs.environment,
                size: inputs.animatedSize(),
                position: inputs.animatedPosition(),
                transform: inputs.transform
            ))
        )
        return outputs
    }

    nonisolated public static func _makeViewList(
        modifier: _GraphValue<Self>,
        inputs: _ViewListInputs,
        body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs
    ) -> _ViewListOutputs {
        makeMultiViewList(modifier: modifier, inputs: inputs, body: body)
    }

    private struct AttachmentPreference: Rule {
        @Attribute var modifier: AccessibilityAttachmentModifier
        @Attribute var environment: EnvironmentValues
        @Attribute var size: ViewSize
        @Attribute var position: ViewOrigin
        @Attribute var transform: ViewTransform

        var value: (inout AccessibilityAttachment.Tree) -> Void {
            var attachment = modifier.storage.value
            if case let .localized(key) = attachment.label {
                attachment.label = .verbatim(key.resolve(in: environment, table: nil, bundle: nil))
            }
            if attachment.identifier != nil || attachment.label != nil {
                var rect = CGRect(origin: .zero, size: size.value)
                rect.convert(to: .global, transform: transform.withPosition(position))
                attachment.frame = rect
            }
            return { tree in tree = .attachment(attachment, tree) }
        }
    }

    fileprivate func changingTraits(adding added: AccessibilityTraits, removing removed: AccessibilityTraits) -> Self {
        var attachment = storage.value
        attachment.traits.formUnion(added)
        attachment.traits.subtract(removed)
        attachment.removedTraits.formUnion(removed)
        attachment.removedTraits.subtract(added)
        return Self(storage: MutableBox(attachment), behavior: behavior)
    }
}

package struct AccessibilityAttachment {
    enum Label {
        case localized(LocalizedStringKey)
        case verbatim(String)
    }

    package var isHidden = false
    var identifier: String?
    var label: Label?
    var frame: CGRect?
    package var traits: AccessibilityTraits = []
    package var removedTraits: AccessibilityTraits = []
}

extension View {
    nonisolated public func accessibilityHidden(
        _ hidden: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(
            content: self,
            modifier: AccessibilityAttachmentModifier(
                storage: MutableBox(AccessibilityAttachment(isHidden: hidden)),
                behavior: nil
            )
        )
    }
}

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Gives this view an identifier for accessibility clients and UI tests.
    nonisolated public func accessibilityIdentifier(
        _ identifier: String
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(
            content: self,
            modifier: AccessibilityAttachmentModifier(
                storage: MutableBox(AccessibilityAttachment(identifier: identifier)),
                behavior: nil
            )
        )
    }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Gives this view a label localized in the view's environment.
    nonisolated public func accessibilityLabel(
        _ label: LocalizedStringKey
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(
            content: self,
            modifier: AccessibilityAttachmentModifier(
                storage: MutableBox(AccessibilityAttachment(label: .localized(label))),
                behavior: nil
            )
        )
    }

    nonisolated public func accessibilityAddTraits(
        _ traits: AccessibilityTraits
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(
            content: self,
            modifier: AccessibilityAttachmentModifier(
                storage: MutableBox(AccessibilityAttachment(traits: traits)),
                behavior: nil
            )
        )
    }

    nonisolated public func accessibilityRemoveTraits(
        _ traits: AccessibilityTraits
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(
            content: self,
            modifier: AccessibilityAttachmentModifier(
                storage: MutableBox(AccessibilityAttachment(removedTraits: traits)),
                behavior: nil
            )
        )
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    /// Gives the existing accessibility attachment a verbatim label.
    nonisolated public func accessibilityLabel<S: StringProtocol>(_ label: S) -> Self {
        var attachment = modifier.storage.value
        attachment.label = .verbatim(String(label))
        return Self(
            content: content,
            modifier: AccessibilityAttachmentModifier(
                storage: MutableBox(attachment),
                behavior: modifier.behavior
            )
        )
    }

    nonisolated public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> Self {
        Self(content: content, modifier: modifier.changingTraits(adding: traits, removing: []))
    }

    nonisolated public func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> Self {
        Self(content: content, modifier: modifier.changingTraits(adding: [], removing: traits))
    }
}

extension AccessibilityAttachment {
    package enum Tree {
        indirect case attachment(AccessibilityAttachment, Tree)
        case branch([Tree])
        case empty
    }

    package struct Key: HostPreferenceKey {
        package static let defaultValue: Tree = .empty

        package static func reduce(value: inout Tree, nextValue: () -> Tree) {
            let nextValue = nextValue()
            switch (value, nextValue) {
            case (_, .empty):
                break
            case (.empty, _):
                value = nextValue
            case let (.branch(lhs), .branch(rhs)):
                value = .branch(lhs + rhs)
            case let (.branch(lhs), _):
                value = .branch(lhs + [nextValue])
            case let (_, .branch(rhs)):
                value = .branch([value] + rhs)
            default:
                value = .branch([value, nextValue])
            }
        }
    }
}

// FIXME
struct AccessibilityFrameModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
    }
}
