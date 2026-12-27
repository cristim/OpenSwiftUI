//
//  AccessibilityAttachmentAdditions.swift
//  OpenSwiftUI

@_spi(Private)
import OpenSwiftUICore

@available(OpenSwiftUI_v2_0, *)
extension View {
    nonisolated public func accessibilityLabel(
        _ label: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(label: .text(label)))
    }

    @_disfavoredOverload
    nonisolated public func accessibilityLabel<S: StringProtocol>(
        _ label: S
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(label: .verbatim(String(label))))
    }

    nonisolated public func accessibilityHint(
        _ hint: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(hint: .text(hint)))
    }

    nonisolated public func accessibilityHint(
        _ hintKey: LocalizedStringKey
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(hint: .localized(hintKey)))
    }

    @_disfavoredOverload
    nonisolated public func accessibilityHint<S: StringProtocol>(
        _ hint: S
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(hint: .verbatim(String(hint))))
    }

    nonisolated public func accessibilityValue(
        _ valueDescription: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(value: .text(valueDescription)))
    }

    nonisolated public func accessibilityValue(
        _ valueKey: LocalizedStringKey
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(value: .localized(valueKey)))
    }

    @_disfavoredOverload
    nonisolated public func accessibilityValue<S: StringProtocol>(
        _ value: S
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(value: .verbatim(String(value))))
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Sets whether VoiceOver always speaks the punctuation in the text of this view.
    nonisolated public func speechAlwaysIncludesPunctuation(_ value: Bool = true) -> some View {
        environment(\.speechAlwaysIncludesPunctuation, value)
    }

    /// Sets the kind of text that this accessibility element holds.
    nonisolated public func accessibilityTextContentType(
        _ value: AccessibilityTextContentType
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(textContentType: value))
    }
}

@available(OpenSwiftUI_v3_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    /// Sets the kind of text that this accessibility element holds.
    nonisolated public func accessibilityTextContentType(_ textContentType: AccessibilityTextContentType) -> Self {
        updatingAttachment { $0.textContentType = textContentType }
    }
}

// The older spellings. Where the newer modifier is missing or needs a later OS, they change the attachment directly.
@available(OpenSwiftUI_v1_0, *)
extension View {
    @available(*, deprecated, renamed: "accessibilityLabel(_:)")
    nonisolated public func accessibility(
        label: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(label: .text(label)))
    }

    @available(*, deprecated, renamed: "accessibilityValue(_:)")
    nonisolated public func accessibility(
        value: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(value: .text(value)))
    }

    @available(*, deprecated, renamed: "accessibilityHint(_:)")
    nonisolated public func accessibility(
        hint: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(hint: .text(hint)))
    }

    @available(*, deprecated, renamed: "accessibilityHidden(_:)")
    nonisolated public func accessibility(
        hidden: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityHidden(hidden)
    }

    @available(*, deprecated, renamed: "accessibilityIdentifier(_:)")
    nonisolated public func accessibility(
        identifier: String
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(identifier: identifier))
    }

    @available(*, deprecated, renamed: "accessibilityAddTraits(_:)")
    nonisolated public func accessibility(
        addTraits traits: AccessibilityTraits
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityAddTraits(traits)
    }

    @available(*, deprecated, renamed: "accessibilityRemoveTraits(_:)")
    nonisolated public func accessibility(
        removeTraits traits: AccessibilityTraits
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityRemoveTraits(traits)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    @available(*, deprecated, renamed: "accessibilityLabel(_:)")
    nonisolated public func accessibility(label: Text) -> ModifiedContent<Content, Modifier> {
        updatingAttachment { $0.label = .text(label) }
    }

    @available(*, deprecated, renamed: "accessibilityValue(_:)")
    nonisolated public func accessibility(value: Text) -> ModifiedContent<Content, Modifier> {
        updatingAttachment { $0.value = .text(value) }
    }

    @available(*, deprecated, renamed: "accessibilityHint(_:)")
    nonisolated public func accessibility(hint: Text) -> ModifiedContent<Content, Modifier> {
        updatingAttachment { $0.hint = .text(hint) }
    }

    @available(*, deprecated, renamed: "accessibilityHidden(_:)")
    nonisolated public func accessibility(hidden: Bool) -> ModifiedContent<Content, Modifier> {
        updatingAttachment { $0.isHidden = hidden }
    }

    @available(*, deprecated, renamed: "accessibilityIdentifier(_:)")
    nonisolated public func accessibility(identifier: String) -> ModifiedContent<Content, Modifier> {
        updatingAttachment { $0.identifier = identifier }
    }

    @available(*, deprecated, renamed: "accessibilityAddTraits(_:)")
    nonisolated public func accessibility(addTraits traits: AccessibilityTraits) -> ModifiedContent<Content, Modifier> {
        accessibilityAddTraits(traits)
    }

    @available(*, deprecated, renamed: "accessibilityRemoveTraits(_:)")
    nonisolated public func accessibility(removeTraits traits: AccessibilityTraits) -> ModifiedContent<Content, Modifier> {
        accessibilityRemoveTraits(traits)
    }
}

@available(OpenSwiftUI_v2_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    nonisolated public func accessibilityLabel(_ label: Text) -> Self {
        updatingAttachment { $0.label = .text(label) }
    }

    nonisolated public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> Self {
        updatingAttachment { $0.label = .localized(labelKey) }
    }

    nonisolated public func accessibilityHint(_ hint: Text) -> Self {
        updatingAttachment { $0.hint = .text(hint) }
    }

    nonisolated public func accessibilityHint(_ hintKey: LocalizedStringKey) -> Self {
        updatingAttachment { $0.hint = .localized(hintKey) }
    }

    @_disfavoredOverload
    nonisolated public func accessibilityHint<S: StringProtocol>(_ hint: S) -> Self {
        updatingAttachment { $0.hint = .verbatim(String(hint)) }
    }

    nonisolated public func accessibilityValue(_ valueDescription: Text) -> Self {
        updatingAttachment { $0.value = .text(valueDescription) }
    }

    nonisolated public func accessibilityValue(_ valueKey: LocalizedStringKey) -> Self {
        updatingAttachment { $0.value = .localized(valueKey) }
    }

    @_disfavoredOverload
    nonisolated public func accessibilityValue<S: StringProtocol>(_ value: S) -> Self {
        updatingAttachment { $0.value = .verbatim(String(value)) }
    }

    nonisolated public func accessibilityIdentifier(_ identifier: String) -> Self {
        updatingAttachment { $0.identifier = identifier }
    }

    nonisolated public func accessibilityHidden(_ hidden: Bool) -> Self {
        updatingAttachment { $0.isHidden = hidden }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension View {
    @_disfavoredOverload
    nonisolated public func accessibilityLabel<S: StringProtocol>(
        _ label: S,
        isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        attaching(AccessibilityAttachment(label: isEnabled ? .verbatim(String(label)) : nil))
    }
}

@available(OpenSwiftUI_v6_0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    /// Sets the hint when `isEnabled` is true, and otherwise leaves the hint as it is.
    nonisolated public func accessibilityHint(_ hint: Text, isEnabled: Bool) -> Self {
        isEnabled ? accessibilityHint(hint) : self
    }

    nonisolated public func accessibilityValue(_ valueKey: LocalizedStringKey, isEnabled: Bool) -> Self {
        isEnabled ? accessibilityValue(valueKey) : self
    }
}

// The helpers carry no availability so that every modifier can call them.
extension View {
    nonisolated func attaching(
        _ attachment: AccessibilityAttachment
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(
            content: self,
            modifier: AccessibilityAttachmentModifier(storage: MutableBox(attachment), behavior: nil)
        )
    }
}

extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    nonisolated func updatingAttachment(_ update: (inout AccessibilityAttachment) -> Void) -> Self {
        var attachment = modifier.storage.value
        update(&attachment)
        return Self(
            content: content,
            modifier: AccessibilityAttachmentModifier(
                storage: MutableBox(attachment),
                behavior: modifier.behavior
            )
        )
    }
}
