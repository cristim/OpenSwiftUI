//
//  MainMenuTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc), .serialized)
struct MainMenuTests {
    private static var fired = 0
    private static var key: Binding<String>?
    private static var disabled: Binding<Bool>?
    private static var name: Binding<String>?
    private static var showsTools: Binding<Bool>?

    private struct CountButton: View {
        @State private var count = 0

        var body: some View {
            Button("Count \(count)") { count += 1 }
        }
    }

    private struct MenuApp: App {
        @State private var key = "k"
        @State private var disabled = false
        @State private var name = "Tools"
        @State private var showsTools = true

        var body: some Scene {
            MainMenuTests.key = $key
            MainMenuTests.disabled = $disabled
            MainMenuTests.name = $name
            MainMenuTests.showsTools = $showsTools
            return Settings { EmptyView() }
                .commands {
                    if showsTools {
                        CommandMenu(name) {
                            Button("Fire") { MainMenuTests.fired += 1 }
                                .keyboardShortcut(KeyEquivalent(Character(key)))
                                .disabled(disabled)
                            CountButton()
                        }
                    }
                    CommandMenu("Debug") { EmptyView() }
                }
        }
    }

    @MainActor
    private struct Fixture {
        let commands: AppKitCommandMenus
        let mainMenu = NSMenu()

        init() {
            _ = NSApplication.shared
            MainMenuTests.fired = 0
            let graph = AppGraph(app: MenuApp())
            graph.instantiate()
            commands = AppKitCommandMenus(graph: graph, appName: "Fonts")
            update()
        }

        func update() {
            commands.update()
            commands.show(in: mainMenu)
        }

        var titles: [String] {
            mainMenu.items.map { $0.submenu?.title ?? "" }
        }

        // What AppKit does before it shows the first command menu.
        func openFirstMenu() throws -> NSMenu {
            let menu = try #require(mainMenu.items[3].submenu)
            menu.delegate?.menuNeedsUpdate?(menu)
            return menu
        }

        @discardableResult
        func press(_ key: String) -> Bool {
            let event = NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: .command,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                characters: key,
                charactersIgnoringModifiers: key,
                isARepeat: false,
                keyCode: 0
            )!
            return mainMenu.performKeyEquivalent(with: event)
        }
    }

    @Test
    func commandMenusFollowTheAppMenuInOrder() {
        let fixture = Fixture()
        #expect(fixture.titles == ["Fonts", "File", "Edit", "Tools", "Debug", "Window", "Help"])
    }

    @Test
    func helpMenuHasTheAppHelpItemWithoutAnyCommandForIt() throws {
        let fixture = Fixture()
        let menu = try #require(fixture.mainMenu.items.last?.submenu)
        #expect(menu.items.map(\.title) == ["Fonts Help"])
        #expect(menu.items.first?.action == #selector(NSApplication.showHelp(_:)))
    }

    @Test
    func changedShortcutAndStateWorkWithoutOpeningTheMenu() throws {
        let fixture = Fixture()
        fixture.press("k")
        #expect(Self.fired == 1)
        try #require(Self.disabled).wrappedValue = true
        fixture.press("k")
        #expect(Self.fired == 1)
        try #require(Self.disabled).wrappedValue = false
        try #require(Self.key).wrappedValue = "j"
        fixture.press("j")
        #expect(Self.fired == 2)
    }

    @Test
    func menuAndItsStateSurviveANewAppBody() throws {
        let fixture = Fixture()
        let item = fixture.mainMenu.items[3]
        try fixture.openFirstMenu().performActionForItem(at: 1)
        #expect(try fixture.openFirstMenu().items[1].title == "Count 1")
        try #require(Self.name).wrappedValue = "Gadgets"
        fixture.update()
        #expect(fixture.mainMenu.items[3] === item)
        #expect(fixture.titles == ["Fonts", "File", "Edit", "Gadgets", "Debug", "Window", "Help"])
        #expect(try fixture.openFirstMenu().items[1].title == "Count 1")
    }

    @Test
    func mainMenuLosesAnOlderMenuRemovedByState() throws {
        let fixture = Fixture()
        try #require(Self.showsTools).wrappedValue = false
        fixture.update()
        #expect(fixture.titles == ["Fonts", "File", "Edit", "Debug", "Window", "Help"])
    }

    @Test
    func aRemovedMenuDropsItsDelegateBeforeTheBarFollows() throws {
        let fixture = Fixture()
        let submenu = try #require(fixture.mainMenu.items[3].submenu)
        try #require(Self.showsTools).wrappedValue = false
        // The search reads the commands again; nothing updated the bar.
        fixture.press("k")
        #expect(submenu.delegate == nil)
        #expect(Self.fired == 0)
    }

    @Test
    func menuItemCarriesEveryModifierAndItsTarget() {
        let target = NSObject()
        let action = #selector(NSObject.copy)
        let item = makeMenuItem(
            .item(
                title: "Copy",
                shortcut: KeyboardShortcut("c", modifiers: [.command, .shift, .control, .option]),
                isEnabled: true,
                action: .perform {}
            ),
            tag: 0,
            target: target,
            action: action
        )
        #expect(item.keyEquivalent == "c")
        #expect(item.keyEquivalentModifierMask == [.command, .shift, .control, .option])
        #expect(item.action == action)
        #expect(item.target === target)
    }
}
#endif
