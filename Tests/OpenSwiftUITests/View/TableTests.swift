//
//  TableTests.swift
//  OpenSwiftUITests

#if os(macOS)
import CoreGraphics
import Foundation
@testable import OpenSwiftUI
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
    func columnWidthsFillSpaceToMaximumAndPreserveHorizontalOverflow() {
        var bounded = TableColumnWidth()
        bounded.update(minimum: 30, ideal: 60, maximum: 100)
        let columns = [bounded, TableColumnWidth()]

        #expect(TableColumnWidth.widths(columns, resized: [:], available: 300) == [100, 200])
        #expect(TableColumnWidth.widths(columns, resized: [:], available: 100) == [60, 120])
        #expect(TableColumnWidth.widths(columns, resized: [0: 160], available: 100) == [100, 120])
        #expect(TableColumnWidth.widths(columns, resized: [0: 1], available: 180) == [30, 150])
    }
}
#endif
