//
//  SelectionContextMenuTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import Testing

private struct MenusReader: View {
    @Environment(\.selectionContextMenus) private var menus
    let report: ([ObjectIdentifier: Any]) -> Void

    var body: some View {
        report(menus)
        return Color.clear
    }
}

@MainActor
struct SelectionContextMenuTests {
    private func binding<Value>(_ value: Value) -> Binding<Value> {
        .constant(value)
    }

    @Test
    func aSelectedRowGivesTheSelectionAndAnotherOneItself() {
        var selected: Set<Int> = [1, 2]
        let selection = ListSelection.set(Binding(get: { selected }, set: { selected = $0 }))

        #expect(contextMenuItems(clicked: 2, selection: selection) == [1, 2])
        #expect(contextMenuItems(clicked: 3, selection: selection) == [3])
        #expect(selected == [1, 2])
        #expect(contextMenuItems(clicked: nil, selection: selection) == [])
    }

    @Test
    func singleSelectionsFollowTheSameRule() {
        let optional = ListSelection.optional(binding(Int?.some(1)))
        let required = ListSelection.required(binding(1))

        for selection in [optional, required] {
            #expect(selection.values == [1])
            #expect(contextMenuItems(clicked: 1, selection: selection) == [1])
            #expect(contextMenuItems(clicked: 2, selection: selection) == [2])
        }
        #expect(ListSelection.optional(binding(Int?.none)).values == [])
    }

    @Test
    @available(macOS 13.0, *)
    func theInnerMenuReplacesTheOneOfItsType() throws {
        var seen: [ObjectIdentifier: Any] = [:]
        var calls: [String] = []
        let content = MenusReader { seen = $0 }
            .contextMenu(forSelectionType: Int.self) { _ in EmptyView() } primaryAction: { _ in
                calls.append("inner")
            }
            .contextMenu(forSelectionType: Int.self) { _ in EmptyView() } primaryAction: { _ in
                calls.append("outer")
            }
            .contextMenu(forSelectionType: String.self) { _ in EmptyView() }
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content)
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()

        let menu = try #require(seen[ObjectIdentifier(Int.self)] as? SelectionContextMenu<Int>)
        menu.primaryAction?([])
        #expect(calls == ["inner"])
        #expect(seen[ObjectIdentifier(String.self)] is SelectionContextMenu<String>)
    }
}
#endif
