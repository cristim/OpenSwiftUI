//
//  NSHostingMenuTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc), .serialized)
struct NSHostingMenuTests {
    private static var fired: [String] = []

    private struct CountButton: View {
        @State private var count = 0

        var body: some View {
            Button("Count \(count)") { count += 1 }
        }
    }

    private struct RevealingButtons: View {
        @State private var revealed = false

        var body: some View {
            Button("Reveal") { revealed = true }
                .keyboardShortcut("a")
            if revealed {
                Button("Revealed") { NSHostingMenuTests.fired.append("Revealed") }
                    .keyboardShortcut("b")
            }
        }
    }

    private func press(_ key: String, in menu: NSMenu) {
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
        _ = menu.performKeyEquivalent(with: event)
    }

    // What AppKit does before it shows a menu.
    private func open(_ menu: NSMenu) {
        menu.delegate?.menuNeedsUpdate?(menu)
    }

    @Test
    func buttonsAreItemsAndOneIsPerformed() {
        _ = NSApplication.shared
        Self.fired = []
        let menu = NSHostingMenu(rootView: Group {
            Button("First") { Self.fired.append("First") }
            Button("Second") { Self.fired.append("Second") }
        })
        #expect(menu.items.map(\.title) == ["First", "Second"])
        menu.performActionForItem(at: 1)
        #expect(Self.fired == ["Second"])
    }

    @Test
    func aNestedMenuHasItsItems() throws {
        _ = NSApplication.shared
        Self.fired = []
        let menu = NSHostingMenu(rootView: Menu {
            Menu {
                Button("Deep") { Self.fired.append("Deep") }
            } label: {
                Text("Inner")
            }
        } label: {
            Text("Outer")
        })
        open(menu)
        let outer = try #require(menu.items.first?.submenu)
        let inner = try #require(outer.items.first?.submenu)
        #expect(inner.items.map(\.title) == ["Deep"])
        inner.performActionForItem(at: 0)
        #expect(Self.fired == ["Deep"])
    }

    @Test
    func changedStateShowsAtTheNextOpening() {
        _ = NSApplication.shared
        let menu = NSHostingMenu(rootView: CountButton())
        open(menu)
        menu.performActionForItem(at: 0)
        open(menu)
        #expect(menu.items.map(\.title) == ["Count 1"])
    }

    @Test
    func aKeyEquivalentFindsAChangedItemWithoutAnOpening() {
        _ = NSApplication.shared
        Self.fired = []
        let menu = NSHostingMenu(rootView: RevealingButtons())
        press("a", in: menu)
        press("b", in: menu)
        #expect(Self.fired == ["Revealed"])
    }

    @Test
    func aDisabledButtonAndADividerAreShownAsSuch() {
        _ = NSApplication.shared
        let menu = NSHostingMenu(rootView: Group {
            Button("On") {}
            Divider()
            Button("Off") {}
                .disabled(true)
        })
        open(menu)
        #expect(menu.items.map(\.isSeparatorItem) == [false, true, false])
        #expect(menu.items.first?.isEnabled == true)
        #expect(menu.items.last?.isEnabled == false)
    }

    @Test
    func aNewRootViewOfTheSameTypeKeepsTheState() {
        _ = NSApplication.shared
        let menu = NSHostingMenu(rootView: CountButton())
        menu.performActionForItem(at: 0)
        menu.rootView = CountButton()
        #expect(menu.items.map(\.title) == ["Count 1"])
    }

    @Test
    func droppingACopyLeavesTheOriginalWorking() {
        _ = NSApplication.shared
        let menu = NSHostingMenu(rootView: CountButton())
        menu.performActionForItem(at: 0)
        open(menu)
        weak var droppedCopy: NSMenu?
        menu.identifier = NSUserInterfaceItemIdentifier("count")
        menu.appearance = NSAppearance(named: .darkAqua)
        autoreleasepool {
            let copy = menu.copy() as? NSMenu
            #expect(copy?.identifier == menu.identifier && copy?.appearance === menu.appearance)
            #expect(copy !== menu)
            #expect(copy?.items.map(\.title) == ["Count 1"])
            droppedCopy = copy
        }
        #expect(droppedCopy == nil)
        open(menu)
        menu.performActionForItem(at: 0)
        open(menu)
        #expect(menu.items.map(\.title) == ["Count 2"])
    }

    // What a copy takes without retaining it goes away with the copy.
    @Test
    func droppingACopyKeepsTheDelegate() {
        _ = NSApplication.shared
        let menu = NSHostingMenu(rootView: Button("Once") {})
        weak var delegate: (any NSMenuDelegate)?
        autoreleasepool { delegate = menu.delegate }
        #expect(delegate != nil)
        autoreleasepool { _ = menu.copy() }
        #expect(delegate != nil)
    }

    @Test
    func theMenuIsReleased() {
        _ = NSApplication.shared
        weak var released: NSMenu?
        autoreleasepool {
            let menu = NSHostingMenu(rootView: Button("Once") {})
            open(menu)
            released = menu
        }
        #expect(released == nil)
    }

    @Test
    func aNewRootViewReplacesTheItems() {
        _ = NSApplication.shared
        let menu = NSHostingMenu(rootView: Button("Old") {})
        menu.rootView = Button("New") {}
        #expect(menu.items.map(\.title) == ["New"])
    }
}
#endif
