//
//  AccessibilityLabeledContent.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: 28161D0154DF546094400EFEC8044F4B (SwiftUI)

import OpenAttributeGraphShims
import OpenCoreGraphicsShims
@_spi(ForOpenSwiftUIOnly)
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
                transform: inputs.transform,
                view: [inputs.position.identifier, inputs.size.identifier]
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
        let view: [AnyAttribute]

        var value: (inout AccessibilityAttachment.Tree) -> Void {
            var attachment = modifier.storage.value
            attachment.view = view
            attachment.behavior = modifier.behavior
            attachment.label = attachment.label?.resolved(in: environment)
            attachment.hint = attachment.hint?.resolved(in: environment)
            attachment.value = attachment.value?.resolved(in: environment)
            for index in attachment.actions.indices {
                attachment.actions[index].name = attachment.actions[index].name?.resolved(in: environment)
            }
            if attachment.needsElement {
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
        case text(Text)
        case verbatim(String)

        func resolved(in environment: EnvironmentValues) -> Label {
            switch self {
            case let .localized(key): .verbatim(key.resolve(in: environment, table: nil, bundle: nil))
            case let .text(text): .verbatim((text.storedAccessibilityLabel ?? text).resolveString(in: environment))
            case .verbatim: self
            }
        }
    }

    package var isHidden = false
    var identifier: String?
    var label: Label?
    var hint: Label?
    var value: Label?
    /// AppKit has no public property for it, so no element reports it.
    var textContentType: AccessibilityTextContentType?
    var behavior: AccessibilityChildBehavior?
    var actions: [Action] = []
    var showMenu: (() -> Void)?
    var escape: (() -> Void)?
    var delete: (() -> Void)?
    var adjust: ((AccessibilityAdjustmentDirection) -> Void)?
    /// The focus states that follow the assistive technology's focus on this element.
    var focusRequests: [FocusRequest] = []
    var frame: CGRect?
    /// The geometry attributes of the content, which tell apart the views of nested attachments.
    var view: [AnyAttribute] = []
    package var traits: AccessibilityTraits = []
    package var removedTraits: AccessibilityTraits = []

    /// The default action has no name.
    struct Action {
        var name: Label?
        var handler: () -> Void
    }

    var hasContent: Bool {
        identifier != nil || label != nil || hint != nil || value != nil || !actions.isEmpty ||
            showMenu != nil || escape != nil || delete != nil ||
            adjust != nil || !focusRequests.isEmpty
    }

    var needsElement: Bool {
        hasContent || behavior != nil
    }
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
    @_disfavoredOverload
    nonisolated public func accessibilityLabel<S: StringProtocol>(_ label: S) -> Self {
        updatingAttachment { $0.label = .verbatim(String(label)) }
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
