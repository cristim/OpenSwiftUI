//
//  PlatformItemTitleTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct PlatformItemTitleTests {
    /// The title a shortcut binding reads from its label's platform item list.
    private func bindingTitle(of label: some View) -> String? {
        let host = NSHostingView(
            rootView: Color.clear
                .keyboardShortcutBindingBehavior(action: {}, label: { label })
                .keyboardShortcut("o")
        )
        host.viewGraph.addPreference(KeyboardShortcutBindingsKey.self)
        return Update.ensure {
            host.updateGraph()
            return host.viewGraph.preferenceValue(KeyboardShortcutBindingsKey.self).first?.title
        }
    }

    @Test
    func textGivesItsTitle() {
        #expect(bindingTitle(of: Text("Open")) == "Open")
    }

    @Test
    func labelGivesItsTitle() {
        #expect(bindingTitle(of: Label("Open", systemImage: "folder")) == "Open")
    }
}
#endif
