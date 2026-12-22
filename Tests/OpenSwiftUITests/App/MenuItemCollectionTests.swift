//
//  MenuItemCollectionTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct MenuItemCollectionTests {
    private func entries(_ content: some View) -> [MenuEntry] {
        let reader = MenuReader()
        reader.setContent(AnyView(content))
        return reader.entries()
    }

    // A separator reads as "-".
    private func titles(_ entries: [MenuEntry]) -> [String] {
        entries.map { entry in
            if case let .item(title, _, _, _) = entry { title } else { "-" }
        }
    }

    @Test
    func buttonsAndDividersKeepTheirOrder() {
        let menu = entries(Group {
            Button("Open") {}
            Divider()
            Button(action: {}) { Label("Close", systemImage: "xmark") }
        })
        #expect(titles(menu) == ["Open", "-", "Close"])
    }

    @Test
    func buttonCarriesItsStateShortcutAndAction() throws {
        var fired = 0
        let menu = entries(Group {
            Button("On") { fired += 1 }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Off") {}
                .disabled(true)
        })
        try #require(menu.count == 2)
        guard case let .item(_, shortcut, isEnabled, .perform(action)) = menu[0],
              case let .item(_, noShortcut, disabled, _) = menu[1]
        else {
            Issue.record("expected two buttons")
            return
        }
        #expect(shortcut == KeyboardShortcut("k", modifiers: [.command, .shift]))
        #expect(isEnabled)
        #expect(noShortcut == nil)
        #expect(!disabled)
        action()
        #expect(fired == 1)
    }

    @Test
    func viewsThatCannotBeItemsAreLeftOut() {
        let menu = entries(Group {
            Button("First") {}
            Picker("Size", selection: .constant(1)) { Text("One").tag(1) }
            Toggle("Flag", isOn: .constant(true))
            Text("Heading")
            Image(systemName: "star")
            TextField("Name", text: .constant(""))
            Color.red
            Button(action: {}) { Color.red }
            Button("Last") {}
        })
        #expect(titles(menu) == ["First", "Last"])
    }

    @Test
    func sectionKeepsItsButtons() {
        let menu = entries(Group {
            Section {
                Button("Inside") {}
            }
        })
        #expect(titles(menu) == ["Inside"])
    }
}
#endif
