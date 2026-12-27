//
//  TextAccessibilityLabelTests.swift
//  OpenSwiftUICoreTests
//
//  Copyright (C) 2026 Darling contributors

@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct TextAccessibilityLabelTests {
    private func label(_ text: Text) -> String? {
        text.storedAccessibilityLabel?.resolveString(in: EnvironmentValues())
    }

    @Test
    func theLabelIsStoredInTheText() {
        #expect(label(Text(verbatim: "*")) == nil)
        #expect(label(Text(verbatim: "*").accessibilityLabel("Inbox")) == "Inbox")
        #expect(label(Text(verbatim: "*").accessibilityLabel("Inbox").bold()) == "Inbox")
        #expect(label(Text(verbatim: "*").accessibilityLabel("Inbox").accessibilityLabel("Archive")) == "Archive")
    }

    @Test
    func theDisplayedTextStays() {
        let text = Text(verbatim: "*").accessibilityLabel("Inbox")
        #expect(text.resolveString(in: EnvironmentValues()) == "*")
        #expect(!text.isStyled())
    }

    @Test
    func theLabelIsPartOfEquality() {
        let text = Text(verbatim: "*").accessibilityLabel("Inbox")
        #expect(text == Text(verbatim: "*").accessibilityLabel("Inbox"))
        #expect(text != Text(verbatim: "*").accessibilityLabel("Archive"))
        #expect(text != Text(verbatim: "*"))
    }
}
