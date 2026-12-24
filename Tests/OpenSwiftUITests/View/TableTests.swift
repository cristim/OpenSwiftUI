//
//  TableTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
@MainActor
struct TableTests {
    private struct Row: Identifiable {
        let id: Int
        let score: Int
    }

    @Test
    func headerSortChangesTheBindingUsedByTheCaller() {
        let rows = [Row(id: 1, score: 2), Row(id: 2, score: 3)]
        var sorted = rows
        var order = [KeyPathComparator(\Row.id)]
        let binding = Binding(get: { order }, set: {
            order = $0
            sorted.sort(using: $0)
        })
        let column = TableColumn("Score", value: \Row.score) { Text(verbatim: String($0.score)) }
        let comparator = column._tableColumns()[0].comparator
        let sorting = TableSorting(binding)

        sorting.activate(comparator)
        #expect(order == [KeyPathComparator(\Row.score), KeyPathComparator(\Row.id)])
        #expect(sorted.map(\.id) == [1, 2])

        sorting.activate(comparator)
        #expect(order == [KeyPathComparator(\Row.score, order: .reverse), KeyPathComparator(\Row.id)])
        #expect(sorted.map(\.id) == [2, 1])
    }

    @Test
    func stringColumnSortsWithItsStandardComparator() throws {
        struct Item: Identifiable {
            let id: Int
            let name: String
        }
        let items = [Item(id: 1, name: "item10"), Item(id: 2, name: "item9"), Item(id: 3, name: "Item2")]
        func sorted<C: View>(_ column: TableColumn<Item, KeyPathComparator<Item>, C, Text>) throws -> [String] {
            let comparator = try #require(column._tableColumns()[0].comparator as? KeyPathComparator<Item>)
            return items.sorted(using: comparator).map(\.name)
        }

        #expect(try sorted(TableColumn("Name", value: \Item.name)) == ["Item2", "item9", "item10"])
        #expect(try sorted(TableColumn("Name", value: \Item.name, comparator: .lexical)) == ["Item2", "item10", "item9"])
    }

    @Test
    func builderKeepsRowsFromTableRowAndForEachInSourceOrder() {
        let rows = [Row(id: 1, score: 0), Row(id: 2, score: 0), Row(id: 3, score: 0), Row(id: 4, score: 0)]
        @TableRowBuilder<Row> func content() -> some TableRowContent<Row> {
            TableRow(rows[3])
            ForEach(rows[1 ... 2]) { TableRow($0) }
            TableRow(rows[0])
        }

        #expect(content()._tableRows().map(\.value.id) == [4, 2, 3, 1])
    }

    @Test
    func forEachWithAnIdentifierBuildsARowForEachElement() {
        let rows = [Row(id: 1, score: 5), Row(id: 2, score: 6)]
        let content = ForEach(["b", "a"], id: \.self) { name in
            TableRow(rows[name == "a" ? 0 : 1])
        }

        #expect(content._tableRows().map(\.value.id) == [2, 1])
    }

    @Test
    func sortableRowsTableReportsItsSortThroughTheBinding() throws {
        var order = [KeyPathComparator(\Row.id)]
        let rows = [Row(id: 1, score: 3), Row(id: 2, score: 2)]
        let table = Table(
            selection: .constant([]),
            sortOrder: Binding(get: { order }, set: { order = $0 })
        ) {
            TableColumn("Score", value: \Row.score) { Text(verbatim: String($0.score)) }
        } rows: {
            ForEach(rows.sorted(using: order)) { TableRow($0) }
        }
        let sorting = try #require(table.sorting)

        #expect(table.rows._tableRows().map(\.value.id) == [1, 2])
        sorting.activate(table.columns._tableColumns()[0].comparator)
        #expect(order.first == KeyPathComparator(\Row.score))
        #expect(rows.sorted(using: order).map(\.id) == [2, 1])
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func clickingARowOfARowsTableSelectsIt() throws {
        try Semantics.v6.test {
            let rows = [Row(id: 1, score: 0), Row(id: 2, score: 0), Row(id: 3, score: 0)]
            var selected: Set<Int> = []
            var order = [KeyPathComparator(\Row.id)]
            let table = Table(
                selection: Binding(get: { selected }, set: { selected = $0 }),
                sortOrder: Binding(get: { order }, set: { order = $0 })
            ) {
                TableColumn("Score", value: \Row.score) { _ in Color.clear.frame(height: 30) }
            } rows: {
                ForEach(rows) { TableRow($0) }
            }
            try withHostedView(table) { window, host in
                let list = try #require(descendants(of: host).last { $0 is NSScrollView } as? NSScrollView)
                let document = try #require(list.contentView.subviews.first)
                let hosted = try #require(document.subviews.first)
                let recognizer = try #require(hosted.gestureRecognizers.first as? AppKitGestureRecognizer)
                let location = document.convert(CGPoint(x: 20, y: 45), to: nil)
                let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
                    try #require(NSEvent.mouseEvent(
                        with: type, location: location, modifierFlags: [], timestamp: 2 + Double(index) / 10,
                        windowNumber: window.windowNumber, context: nil, eventNumber: index + 1, clickCount: 1,
                        pressure: index == 0 ? 1 : 0
                    ))
                }
                Update.perform {
                    recognizer.mouseDown(with: events[0])
                    recognizer.mouseUp(with: events[1])
                }
                #expect(selected == [2])
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    @available(macOS 14.0, *)
    func hoveringARowCallsOnlyItsClosureOnEnterAndExit() throws {
        try Semantics.v6.test {
            let rows = [Row(id: 1, score: 0), Row(id: 2, score: 0)]
            var calls: [String] = []
            let table = Table(selection: .constant([]), sortOrder: .constant([KeyPathComparator(\Row.id)])) {
                TableColumn("Score", value: \Row.score) { _ in Color.clear.frame(height: 30) }
            } rows: {
                TableRow(rows[0]).onHover { calls.append("1 \($0)") }.onHover { calls.append("outer 1 \($0)") }
                TableRow(rows[1]).onHover { calls.append("2 \($0)") }
            }
            try withHostedView(table) { window, host in
                // The views that track the pointer, from the top row down.
                let trackers = descendants(of: host)
                    .filter { String(describing: type(of: $0)) == "HoverView" }
                    .sorted { $0.convert($0.bounds, to: nil).midY > $1.convert($1.bounds, to: nil).midY }
                try #require(trackers.count == 2)
                func event(_ type: NSEvent.EventType) throws -> NSEvent {
                    try #require(NSEvent.enterExitEvent(
                        with: type, location: trackers[1].convert(CGPoint(x: 5, y: 5), to: nil), modifierFlags: [],
                        timestamp: 1, windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                        trackingNumber: 0, userData: nil
                    ))
                }

                trackers[1].mouseEntered(with: try event(.mouseEntered))
                trackers[1].mouseEntered(with: try event(.mouseEntered))
                #expect(calls == ["2 true"])
                trackers[1].mouseExited(with: try event(.mouseExited))
                #expect(calls == ["2 true", "2 false"])

                calls = []
                trackers[0].mouseEntered(with: try event(.mouseEntered))
                #expect(calls == ["1 true", "outer 1 true"])
            }
        }
    }

    @available(macOS 14.0, *)
    private struct HoverTable: View {
        let rows: [Row]
        let action: (Bool) -> Void

        var body: some View {
            Table(selection: .constant([]), sortOrder: .constant([KeyPathComparator(\Row.id)])) {
                TableColumn("Score", value: \Row.score) { _ in Color.clear.frame(height: 30) }
            } rows: {
                ForEach(rows) { TableRow($0).onHover(perform: action) }
            }
            .frame(width: 240, height: 200)
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    @available(macOS 14.0, *)
    func aHoveredRowThatIsRemovedReportsThatThePointerLeft() throws {
        try Semantics.v6.test {
            var calls: [Bool] = []
            let row = Row(id: 1, score: 0)
            _ = NSApplication.shared
            let host = NSHostingView(rootView: HoverTable(rows: [row]) { calls.append($0) })
            host.sizingOptions = []
            host.frame = CGRect(x: 0, y: 0, width: 240, height: 200)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            defer { window.close() }
            func settle() {
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
                host.layoutSubtreeIfNeeded()
            }
            settle()
            let tracker = try #require(descendants(of: host).first { String(describing: type(of: $0)) == "HoverView" })
            tracker.mouseEntered(with: try #require(NSEvent.enterExitEvent(
                with: .mouseEntered, location: tracker.convert(CGPoint(x: 5, y: 5), to: nil), modifierFlags: [],
                timestamp: 1, windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                trackingNumber: 0, userData: nil
            )))
            #expect(calls == [true])

            host.rootView = HoverTable(rows: []) { calls.append($0) }
            settle()
            #expect(calls == [true, false])
        }
    }

    @Test
    func columnWidthsFillSpaceToMaximumAndPreserveHorizontalOverflow() {
        var bounded = TableColumnWidth()
        bounded.update(minimum: 30, ideal: 60, maximum: 100)
        let columns = [bounded, TableColumnWidth()]

        #expect(TableColumnWidth.widths(columns, resized: [:], available: 300) == [100, 200])
        #expect(TableColumnWidth.widths(columns, resized: [:], available: 100) == [60, 120])
        #expect(TableColumnWidth.widths(columns, resized: [0: 160], available: 100) == [100, 120])
        #expect(TableColumnWidth.widths(columns, resized: [0: 1], available: 180) == [30, 150])
    }

    private func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }

    private func withHostedView<Content: View>(
        _ content: Content,
        check: (NSWindow, NSView) throws -> Void
    ) throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 240, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content.frame(width: frame.width, height: frame.height))
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        host.layoutSubtreeIfNeeded()
        try check(window, host)
    }
}
#endif
