//
//  TableTests.swift
//  OpenSwiftUITests

#if os(macOS)
import CoreGraphics
import Foundation
@testable import OpenSwiftUI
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
    func columnWidthsFillSpaceToMaximumAndPreserveHorizontalOverflow() {
        var bounded = TableColumnWidth()
        bounded.update(minimum: 30, ideal: 60, maximum: 100)
        let columns = [bounded, TableColumnWidth()]

        #expect(TableColumnWidth.widths(columns, resized: [:], available: 300) == [100, 200])
        #expect(TableColumnWidth.widths(columns, resized: [:], available: 100) == [60, 120])
        #expect(TableColumnWidth.widths(columns, resized: [0: 160], available: 100) == [100, 120])
        #expect(TableColumnWidth.widths(columns, resized: [0: 1], available: 180) == [30, 150])
    }

    @Test
    func tupleColumnContentIsLaidOutAsItsValue() {
        typealias Plain = TableColumn<Row, Never, Text, Text>
        typealias Sorted = TableColumn<Row, KeyPathComparator<Row>, Text, Text>
        typealias Content = TupleTableColumnContent<Row, KeyPathComparator<Row>, (Sorted, Plain)>

        #expect(MemoryLayout<Content>.size == MemoryLayout<(Sorted, Plain)>.size)
        #expect(MemoryLayout<Content>.stride == MemoryLayout<(Sorted, Plain)>.stride)
    }

    @Test
    func tupleColumnsKeepSourceOrderAcrossNestingAndSortTypes() {
        typealias Builder = TableColumnBuilder<Row, KeyPathComparator<Row>>
        var cells: [String] = []
        func cell(_ name: String) -> Text {
            cells.append(name)
            return Text(verbatim: name)
        }
        let nested = Builder.buildBlock(
            TableColumn("ID", value: \Row.id) { _ in cell("id") },
            TableColumn("Plain") { (_: Row) in cell("plain") }
        )
        let content = Builder.buildBlock(
            nested,
            TableColumn("Score", value: \Row.score) { _ in cell("score") },
            TableColumn("Last") { (_: Row) in cell("last") }
        )

        let columns = content._tableColumns()
        for column in columns {
            _ = column.makeCell(Row(id: 1, score: 2))
        }
        #expect(cells == ["id", "plain", "score", "last"])
        #expect(columns.map { $0.comparator as? KeyPathComparator<Row> } == [
            KeyPathComparator(\Row.id), nil, KeyPathComparator(\Row.score), nil,
        ])
    }

    @Test
    func optionalConditionalAndGroupColumnsSupplyTheirActiveColumns() {
        typealias Column = TableColumn<Row, Never, Text, Text>
        var cells: [String] = []
        func column(_ name: String) -> Column {
            TableColumn(LocalizedStringKey(name)) { (_: Row) in
                cells.append(name)
                return Text(verbatim: name)
            }
        }
        let content = TableColumnBuilder<Row, Never>.buildBlock(
            Column?.none,
            _ConditionalContent<Column, Column>(__storage: .falseContent(column("else"))),
            Group<TupleTableColumnContent<Row, Never, (Column, Column)>> {
                column("first")
                column("second")
            }
        )

        let columns = content._tableColumns()
        for column in columns {
            _ = column.makeCell(Row(id: 1, score: 2))
        }
        #expect(cells == ["else", "first", "second"])
        #expect(Column?.some(column("some"))._tableColumns().count == 1)
    }

    @Test
    func stringTitledColumnsSortByValueAndByStandardStringOrder() throws {
        struct File: Identifiable {
            let id: Int
            let name: String
        }
        let title = "Name"
        let files = [File(id: 1, name: "file10"), File(id: 2, name: "file2")]
        let named = TableColumn(title, value: \File.name)
        let numbered = TableColumn(title, value: \File.id) { (file: File) in Text(verbatim: file.name) }

        let byName = try #require(named._tableColumns()[0].comparator as? KeyPathComparator<File>)
        #expect(files.sorted(using: byName).map(\.id) == [2, 1])
        let byID = try #require(numbered._tableColumns()[0].comparator as? KeyPathComparator<File>)
        #expect(files.reversed().sorted(using: byID).map(\.id) == [1, 2])
    }

    @Test
    func tableKeepsSelectionAndSortOrderBindings() throws {
        var selection: Set<Int> = [2]
        var order = [KeyPathComparator(\Row.id)]
        let table = Table(
            [Row(id: 1, score: 2)],
            selection: Binding(get: { selection }, set: { selection = $0 }),
            sortOrder: Binding(get: { order }, set: { order = $0 })
        ) {
            TableColumn("Score", value: \Row.score) { Text(verbatim: String($0.score)) }
        }
        let fields = Dictionary(uniqueKeysWithValues: Mirror(reflecting: table).children.map { ($0.label, $0.value) })
        guard case let .set(kept) = try #require(fields["selection"] as? ListSelection<Int>) else {
            Issue.record("the Set binding is not kept as a set selection")
            return
        }
        let sorting = try #require(fields["sorting"] as? TableSorting)

        sorting.activate(KeyPathComparator(\Row.score))
        #expect(order.first == KeyPathComparator(\Row.score))
        #expect(kept.wrappedValue == [2])
    }

    @Test
    func tableStyleReachesTheEnvironmentOnlyWhenInset() throws {
        struct OtherStyle: TableStyle {
            func makeBody(configuration: Configuration) -> some View { EmptyView() }
        }
        typealias Written = ModifiedContent<Text, _EnvironmentKeyWritingModifier<InsetTableStyle?>>

        let inset = try #require(Text(verbatim: "").tableStyle(.inset) as? Written)
        #expect(inset.modifier.value != nil)
        let other = try #require(Text(verbatim: "").tableStyle(OtherStyle()) as? Written)
        #expect(other.modifier.value == nil)
    }

    @Test
    func rowAlternationComesFromTheSettingThenTheStyle() {
        let striped = InsetTableStyle()
        let plain = InsetTableStyle(alternatesRowBackgrounds: false)

        #expect(TableAppearance(style: nil, alternatingRows: nil).alternatesRows)
        #expect(TableAppearance(style: striped, alternatingRows: nil).alternatesRows)
        #expect(!TableAppearance(style: plain, alternatingRows: nil).alternatesRows)
        #expect(TableAppearance(style: plain, alternatingRows: true).alternatesRows)
        #expect(!TableAppearance(style: nil, alternatingRows: false).alternatesRows)
    }

    @Test
    func insetColumnsLeaveRoomOnBothSides() {
        let columns = [TableColumnWidth(), TableColumnWidth()]
        let inset = TableAppearance(style: InsetTableStyle(), alternatingRows: nil)
        let plain = TableAppearance(style: nil, alternatingRows: nil)

        #expect(inset.columnWidths(columns, resized: [:], available: 400) == [184, 184])
        #expect(plain.columnWidths(columns, resized: [:], available: 400) == [200, 200])
    }
}
#endif
