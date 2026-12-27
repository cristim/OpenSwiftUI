//
//  AccessibilityHintTests.swift
//  OpenSwiftUITests
//
//  Copyright (C) 2026 Darling contributors

@testable import OpenSwiftUI
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct AccessibilityHintTests {
    private func string(_ label: AccessibilityAttachment.Label?) -> String? {
        guard case let .verbatim(string) = label?.resolved(in: EnvironmentValues()) else {
            return nil
        }
        return string
    }

    @Test
    func aStringIsTheHintOfAView() {
        let string = "Buys the item"
        #expect(self.string(Color.red.accessibilityHint(string).modifier.storage.value.hint) == "Buys the item")
        #expect(self.string(Color.red.accessibilityHint(string.dropLast(5)).modifier.storage.value.hint) == "Buys the")
    }

    @Test
    func onlyAnEnabledHintIsApplied() {
        let first = Color.red.accessibilityHint(Text(verbatim: "first"))
        let enabled = first.accessibilityHint(Text(verbatim: "second"), isEnabled: true)
        #expect(string(enabled.modifier.storage.value.hint) == "second")
        let disabled = first.accessibilityHint(Text(verbatim: "second"), isEnabled: false)
        #expect(string(disabled.modifier.storage.value.hint) == "first")
        let none = Color.red.accessibilityLabel("label").accessibilityHint(Text(verbatim: "hint"), isEnabled: false)
        #expect(string(none.modifier.storage.value.hint) == nil)
        #expect(string(none.modifier.storage.value.label) == "label")
    }

    @Test
    func aTextDescribesAViewWithItsOwnLabel() {
        let text: Text = Text(verbatim: "*").accessibilityLabel("Inbox")
        #expect(string(Color.red.accessibilityLabel(text).modifier.storage.value.label) == "Inbox")
        #expect(string(Color.red.accessibilityHint(text).modifier.storage.value.hint) == "Inbox")
    }
}
