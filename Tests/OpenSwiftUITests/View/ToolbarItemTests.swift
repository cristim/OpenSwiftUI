//
//  ToolbarItemTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct ToolbarItemTests {
    @MainActor
    private final class Fixture {
        let bridge = AppKitToolbarBridge()
        let window: NSWindow
        private var seed: UInt32 = 0

        init() {
            _ = NSApplication.shared
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 400, height: 200),
                styleMask: [.titled],
                backing: .buffered,
                defer: true
            )
        }

        func show(_ ids: [String]) {
            show(ids.flatMap { id in
                toolbarElements(ToolbarItem(id: id, showsByDefault: true) {
                    Color.red.frame(width: 20, height: 20)
                })
            })
        }

        func showUnnamed(_ count: Int) {
            show((0 ..< count).flatMap { _ in
                toolbarElements(ToolbarItem { Color.red.frame(width: 20, height: 20) })
            })
        }

        func show(_ items: [ToolbarElement]) {
            seed += 1
            bridge.update(
                items.map { ToolbarPreferenceKey.Item(element: $0, environment: EnvironmentValues()) },
                seed: VersionSeed(value: seed),
                in: window
            )
        }

        func view(at index: Int) throws -> NSView {
            let toolbar = try #require(window.toolbar)
            let item = bridge.toolbar(
                toolbar,
                itemForItemIdentifier: bridge.identifiers[index],
                willBeInsertedIntoToolbar: true
            )
            return try #require(item?.view)
        }
    }

    @Test
    func identifiersFollowTheIDsNotThePositions() {
        let fixture = Fixture()
        fixture.show(["info", "size"])
        let before = fixture.bridge.identifiers
        fixture.show(["size", "info"])
        #expect(Set(before).count == 2)
        #expect(fixture.bridge.identifiers == before.reversed())
    }

    @Test
    func equalIDsGetDifferentIdentifiers() {
        let fixture = Fixture()
        fixture.show(["info", "info", "info.2"])
        #expect(Set(fixture.bridge.identifiers).count == 3)
    }

    @Test
    func aRemainingItemKeepsItsViewWhenAnotherIsAdded() throws {
        let fixture = Fixture()
        fixture.show(["info"])
        let host = try fixture.view(at: 0)
        fixture.show(["size", "info"])
        #expect(try fixture.view(at: 1) === host)
        #expect(try fixture.view(at: 0) !== host)
    }

    // The new item may be the first one, so the old view is not its own.
    @Test
    func unnamedItemsGetNewViewsWhenTheirNumberChanges() throws {
        let fixture = Fixture()
        fixture.showUnnamed(1)
        let host = try fixture.view(at: 0)
        fixture.showUnnamed(2)
        #expect(try fixture.view(at: 0) !== host)
        #expect(try fixture.view(at: 1) !== host)
    }

    // As on macOS: a Spacer or a view without a size counts, an EmptyView does not.
    @Test
    func anItemShowsOnlyTheFirstViewOfItsContent() throws {
        func size(@ViewBuilder _ content: () -> some View) throws -> CGSize {
            let fixture = Fixture()
            fixture.show(toolbarElements(ToolbarItem(content: content)))
            return try fixture.view(at: 0).frame.size
        }
        let first = Color.red.frame(width: 20, height: 20)
        let second = Color.blue.frame(width: 30, height: 30)
        let expected = CGSize(width: 20, height: 20)
        #expect(try size { first; second } == expected)
        #expect(try size { first; Spacer() } == expected)
        #expect(try size { EmptyView(); first; second } == expected)
        #expect(try size { ForEach(0 ..< 2, id: \.self) { _ in first } } == expected)
        #expect(try size { Color.red.frame(width: 0, height: 0); second } == .zero)
    }

    // The size is that of our one row. macOS makes an item for each view.
    @Test(.disabled(if: attributeGraphVendor == .oag))
    func plainToolbarViewsAllStayVisible() throws {
        let root = Color.gray.toolbar {
            Color.red.frame(width: 20, height: 20)
            Color.blue.frame(width: 30, height: 30)
        }
        let host = NSHostingView(rootView: root)
        let items = Update.ensure {
            host.viewGraph.addPreference(ToolbarPreferenceKey.self)
            host.updateGraph()
            return host.viewGraph.preferenceValues()[ToolbarPreferenceKey.self].value
        }
        let fixture = Fixture()
        fixture.show(items.map(\.element))
        #expect(fixture.bridge.identifiers.count == 1)
        #expect(try fixture.view(at: 0).frame.size == CGSize(width: 58, height: 30))
    }

    // As on macOS. A radio group keeps its label there.
    @Test
    func aToolbarNeverShowsTheLabelOfASegmentedPicker() {
        _ = NSApplication.shared
        func size(_ label: some View, _ style: some PickerStyle, inToolbar: Bool = true) -> CGSize {
            let picker = Picker(selection: .constant(0)) {
                Text("a").tag(0)
                Text("b").tag(1)
            } label: {
                label
            }
            .pickerStyle(style)
            let view = inToolbar ? AnyView(picker.styleContext(.toolbar)) : AnyView(picker)
            return NSHostingView(rootView: view.fixedSize()).idealSize()
        }
        let bare = size(EmptyView(), .segmented)
        #expect(size(Text("A longer label"), .segmented) == bare)
        #expect(size(Text(""), .segmented) == bare)
        #expect(size(Text("A longer label"), .segmented, inToolbar: false).height > bare.height)
        #expect(size(Text("A longer label"), .radioGroup).height > size(EmptyView(), .radioGroup).height)
    }

    @Test
    func anItemNotShownByDefaultIsLeftOut() {
        let hidden = ToolbarItem(id: "hidden", showsByDefault: false) { Color.red }
        let shown = ToolbarItem(id: "shown", showsByDefault: true) { Color.red }
        #expect(toolbarElements(hidden).isEmpty)
        #expect(toolbarElements(shown).map(\.id) == ["shown"])
    }
}
#endif
