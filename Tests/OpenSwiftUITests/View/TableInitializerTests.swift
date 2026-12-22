//
//  TableInitializerTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import Testing

@MainActor
struct TableInitializerTests {
    private struct Row: Identifiable {
        let id: Int
    }

    private let rows = [Row(id: 1), Row(id: 2), Row(id: 3)]
    private let title = "ID"

    private func selection(of table: Any) -> ListSelection<Int>? {
        Mirror(reflecting: table).children.first { $0.label == "selection" }?.value as? ListSelection<Int>
    }

    @Test
    func tableWithoutSelectionIsUnselectable() throws {
        let table = Table(rows) {
            TableColumn(title) { (row: Row) in Text(verbatim: String(row.id)) }
        }

        let kept = try #require(selection(of: table))
        #expect(!kept.isSelectable)
    }

    @Test
    func singleSelectionTakesTheClickedRow() throws {
        var selected: Int? = nil
        let table = Table(rows, selection: Binding(get: { selected }, set: { selected = $0 })) {
            TableColumn(title) { (row: Row) in Text(verbatim: String(row.id)) }
        }
        let kept = try #require(selection(of: table))
        var anchor: Int? = nil
        func click(_ value: Int, extending: Bool = false, toggling: Bool = false) {
            anchor = kept.click(value, rows: [1, 2, 3], anchor: anchor, extending: extending, toggling: toggling)
        }

        click(2)
        #expect(selected == 2)
        click(3, extending: true)
        #expect(selected == 3)
        click(1, extending: true)
        #expect(selected == 1)
        click(1, toggling: true)
        #expect(selected == nil)
        click(3, extending: true)
        #expect(selected == 3)
    }
}
#endif
