//
//  AccessibilityOlderModifierTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import Testing

@MainActor
struct AccessibilityOlderModifierTests {
    private func text(_ label: AccessibilityAttachment.Label?) -> Text? {
        guard case let .text(text) = label else {
            return nil
        }
        return text
    }

    @Test
    func viewFormsAttachTheirProperty() {
        let view = Color.red
        let label = view.accessibility(label: Text(verbatim: "l")).modifier.storage.value
        #expect(text(label.label) == Text(verbatim: "l"))
        let value = view.accessibility(value: Text(verbatim: "v")).modifier.storage.value
        #expect(text(value.value) == Text(verbatim: "v"))
        let hint = view.accessibility(hint: Text(verbatim: "h")).modifier.storage.value
        #expect(text(hint.hint) == Text(verbatim: "h"))
        #expect(view.accessibility(hidden: true).modifier.storage.value.isHidden)
        #expect(view.accessibility(identifier: "i").modifier.storage.value.identifier == "i")
        #expect(view.accessibility(addTraits: .isButton).modifier.storage.value.traits == .isButton)
        #expect(view.accessibility(removeTraits: .isImage).modifier.storage.value.removedTraits == .isImage)
    }

    @Test
    func attachmentFormsChangeTheSameAttachment() {
        let first = Color.red.accessibility(label: Text(verbatim: "l"))
        let all = first
            .accessibility(value: Text(verbatim: "v"))
            .accessibility(hint: Text(verbatim: "h"))
            .accessibility(hidden: true)
            .accessibility(identifier: "i")
            .accessibility(addTraits: [.isButton, .isHeader])
            .accessibility(removeTraits: .isHeader)
        // Not a second attachment around the first.
        #expect(type(of: all) == type(of: first))
        let attachment = all.modifier.storage.value
        #expect(text(attachment.label) == Text(verbatim: "l"))
        #expect(text(attachment.value) == Text(verbatim: "v"))
        #expect(text(attachment.hint) == Text(verbatim: "h"))
        #expect(attachment.isHidden)
        #expect(attachment.identifier == "i")
        #expect(attachment.traits == .isButton)
        #expect(attachment.removedTraits == .isHeader)

        let relabelled = all.accessibility(label: Text(verbatim: "m")).accessibility(hidden: false)
        #expect(type(of: relabelled) == type(of: first))
        #expect(text(relabelled.modifier.storage.value.label) == Text(verbatim: "m"))
        #expect(!relabelled.modifier.storage.value.isHidden)
        // The earlier view keeps its own attachment.
        #expect(text(first.modifier.storage.value.label) == Text(verbatim: "l"))
        #expect(text(first.modifier.storage.value.value) == nil)
    }

    @Test
    func traitReversalAndNewerOverloadsKeepOneAttachment() {
        let first = Color.red.accessibility(label: Text(verbatim: "l"))
        let updated = first
            .accessibility(removeTraits: .isButton)
            .accessibility(addTraits: .isButton)
            .accessibilityHint(Text(verbatim: "h"))
            .accessibilityValue(Text(verbatim: "v"))
            .accessibilityHidden(true)
        #expect(type(of: updated) == type(of: first))
        let attachment = updated.modifier.storage.value
        #expect(attachment.traits == .isButton)
        #expect(attachment.removedTraits.isEmpty)
        #expect(text(attachment.hint) == Text(verbatim: "h"))
        #expect(text(attachment.value) == Text(verbatim: "v"))
        #expect(attachment.isHidden)

        let directHint = Color.red.accessibilityHint(Text(verbatim: "direct")).modifier.storage.value
        #expect(text(directHint.hint) == Text(verbatim: "direct"))
    }
}
#endif
