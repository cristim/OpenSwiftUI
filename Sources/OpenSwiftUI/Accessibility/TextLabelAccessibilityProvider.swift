//
//  TextLabelAccessibilityProvider.swift
//  OpenSwiftUI
//
//  Copyright (C) 2026 Darling contributors

import OpenAttributeGraphShims
import OpenCoreGraphicsShims
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

/// Reports the accessibility label of a text that has one of its own.
struct TextLabelAccessibilityProvider: TextAccessibilityProvider {
    static func makeView(
        content: StyledTextContentView,
        text: Text,
        resolved: ResolvedStyledText
    ) -> some View {
        content
    }

    // Not a modifier of the content view: that costs every text several attributes, labelled or not.
    static func makeAccessibility(
        text: Attribute<Text>,
        inputs: _ViewInputs,
        outputs: inout _ViewOutputs
    ) {
        outputs.preferences.makePreferenceTransformer(
            inputs: inputs.preferences,
            key: AccessibilityAttachment.Key.self,
            transform: Attribute(TextLabelPreference(
                text: text,
                environment: inputs.environment,
                size: inputs.size,
                position: inputs.position,
                transform: inputs.transform
            ))
        )
    }
}

private struct TextLabelPreference: Rule {
    @Attribute var text: Text
    @Attribute var environment: EnvironmentValues
    @Attribute var size: ViewSize
    @Attribute var position: ViewOrigin
    @Attribute var transform: ViewTransform

    var value: (inout AccessibilityAttachment.Tree) -> Void {
        guard text.storedAccessibilityLabel != nil else { return { _ in } }
        var attachment = AccessibilityAttachment(label: .text(text).resolved(in: environment))
        // The attributes that an attachment around the text has too, so that the two describe one element.
        attachment.view = [$position.identifier, $size.identifier]
        var frame = CGRect(origin: .zero, size: size.value)
        frame.convert(to: .global, transform: transform.withPosition(position))
        attachment.frame = frame
        return { tree in tree = .attachment(attachment, tree) }
    }
}

/// Lets the texts of a view graph report their accessibility labels.
struct TextLabelAccessibilityFeature: ViewGraphFeature {
    func modifyViewInputs(inputs: inout _ViewInputs, graph: ViewGraph) {
        inputs.textAccessibilityProvider = TextLabelAccessibilityProvider.self
    }
}
