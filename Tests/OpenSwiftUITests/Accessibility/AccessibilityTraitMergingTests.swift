//
//  AccessibilityTraitMergingTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import Testing

@MainActor
struct AccessibilityTraitMergingTests {
    /// The attachment left when `outer` was applied after `inner` to the same view.
    private func merged(
        _ outer: AccessibilityAttachment, over inner: AccessibilityAttachment
    ) throws -> AccessibilityAttachment {
        let tree = AccessibilityAttachment.Tree.attachment(outer, .attachment(inner, .empty))
        guard case let .attachment(attachment, .empty) = tree.merged() else {
            throw NotMerged()
        }
        return attachment
    }

    private struct NotMerged: Error {}

    @Test
    func outerTraitsReachTheMergedElement() throws {
        let attachment = try merged(
            AccessibilityAttachment(hint: .verbatim("h"), traits: .isButton),
            over: AccessibilityAttachment(label: .verbatim("l"), traits: .isHeader)
        )
        #expect(attachment.traits == [.isButton, .isHeader])
    }

    @Test
    func theOuterAttachmentWinsOverTraits() throws {
        let attachment = try merged(
            AccessibilityAttachment(hint: .verbatim("h"), traits: .isHeader, removedTraits: .isSelected),
            over: AccessibilityAttachment(label: .verbatim("l"), traits: .isSelected, removedTraits: .isHeader)
        )
        #expect(attachment.traits == .isHeader)
        #expect(attachment.removedTraits == .isSelected)
    }

    @Test
    func anAttachmentWithOnlyTraitsIsKept() throws {
        let label = AccessibilityAttachment(label: .verbatim("l"))
        let outer = try merged(AccessibilityAttachment(traits: .isButton), over: label)
        #expect(outer.traits == .isButton)
        #expect(outer.hasContent)
        let inner = try merged(label, over: AccessibilityAttachment(removedTraits: .isImage))
        #expect(inner.removedTraits == .isImage)
        #expect(inner.hasContent)
    }
}
#endif
