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

    @Test
    func standaloneTraitsAttachmentIsRetainedWithoutNeedingAnElement() throws {
        let tree = AccessibilityAttachment.Tree.attachment(
            AccessibilityAttachment(traits: .isHeader), .empty
        )
        guard case let .attachment(attachment, .empty) = tree.merged() else {
            throw NotMerged()
        }
        #expect(attachment.traits == .isHeader)
        #expect(!attachment.hasContent)
        #expect(!attachment.needsElement)
    }

    @Test
    func traitsRespectBehaviorAndHiddenBoundaries() throws {
        let ignored = try merged(
            AccessibilityAttachment(traits: .isButton),
            over: AccessibilityAttachment(label: .verbatim("l"), behavior: .ignore)
        )
        #expect(ignored.traits == .isButton)
        #expect(ignored.behavior == .ignore)

        let outerBehavior = AccessibilityAttachment.Tree.attachment(
            AccessibilityAttachment(label: .verbatim("l"), behavior: .ignore),
            .attachment(AccessibilityAttachment(traits: .isButton), .empty)
        ).merged()
        guard case let .attachment(outer, .attachment(inner, .empty)) = outerBehavior else {
            throw NotMerged()
        }
        #expect(outer.traits.isEmpty)
        #expect(inner.traits == .isButton)

        let overHidden = AccessibilityAttachment.Tree.attachment(
            AccessibilityAttachment(traits: .isButton),
            .attachment(AccessibilityAttachment(isHidden: true), .empty)
        ).merged()
        guard case let .attachment(hOuter, .attachment(hInner, .empty)) = overHidden else {
            throw NotMerged()
        }
        #expect(hOuter.traits == .isButton)
        #expect(hInner.isHidden)
    }
}
#endif
