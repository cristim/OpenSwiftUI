// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import CoreGraphics
public import Foundation
public import OpenSwiftUICore

/// The row content supplied to a Table.
@available(OpenSwiftUI_v3_0, *)
@MainActor @preconcurrency
public protocol TableRowContent<TableRowValue> {
    associatedtype TableRowValue: Identifiable = TableRowBody.TableRowValue
    associatedtype TableRowBody: TableRowContent

    var tableRowBody: TableRowBody { get }
    func _tableRows() -> [TableRowValue]
}

@available(OpenSwiftUI_v3_0, *)
extension TableRowContent {
    public func _tableRows() -> [TableRowValue] {
        guard let rows = tableRowBody as? any TableRowContent<TableRowValue> else { return [] }
        return rows._tableRows()
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableRowContent where TableRowBody == Never {
    public var tableRowBody: Never { preconditionFailure("Primitive table rows have no body") }
}

@available(OpenSwiftUI_v3_0, *)
extension Never: TableRowContent {
    public typealias TableRowBody = Never
}

/// Table rows produced from a collection's identifiable elements.
@available(OpenSwiftUI_v3_0, *)
public nonisolated struct TableForEachContent<Data: RandomAccessCollection> where Data.Element: Identifiable {
    let data: Data
}

@available(OpenSwiftUI_v3_0, *)
extension TableForEachContent: TableRowContent {
    public typealias TableRowBody = Never
    public typealias TableRowValue = Data.Element

    public func _tableRows() -> [Data.Element] { Array(data) }
}

/// A table with aligned headers and cells, and optional selection or sorting controls.
@available(OpenSwiftUI_v3_0, *)
public nonisolated struct Table<Value, Rows: TableRowContent, Columns: TableColumnContent>: View
where Value == Rows.TableRowValue, Value == Columns.TableRowValue {
    private let rows: Rows
    private let columns: Columns
    private let selection: ListSelection<Value.ID>
    private let sorting: TableSorting?

    public init<Data: RandomAccessCollection>(
        _ data: Data,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    ) where Rows == TableForEachContent<Data>, Columns.TableRowValue == Data.Element {
        self.rows = TableForEachContent(data: data)
        self.columns = columns()
        self.selection = .unselectable
        self.sorting = nil
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data,
        selection: Binding<Value.ID?>,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    ) where Rows == TableForEachContent<Data>, Columns.TableRowValue == Data.Element {
        self.rows = TableForEachContent(data: data)
        self.columns = columns()
        self.selection = .optional(selection)
        self.sorting = nil
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data,
        selection: Binding<Set<Value.ID>>,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    ) where Rows == TableForEachContent<Data>, Columns.TableRowValue == Data.Element {
        self.rows = TableForEachContent(data: data)
        self.columns = columns()
        self.selection = .set(selection)
        self.sorting = nil
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data,
        sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    ) where Rows == TableForEachContent<Data>, Columns.TableRowValue == Data.Element, Data.Element == Sort.Compared {
        self.rows = TableForEachContent(data: data)
        self.columns = columns()
        self.selection = .unselectable
        self.sorting = TableSorting(sortOrder)
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data,
        selection: Binding<Set<Value.ID>>,
        sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    ) where Rows == TableForEachContent<Data>, Columns.TableRowValue == Data.Element, Data.Element == Sort.Compared {
        self.rows = TableForEachContent(data: data)
        self.columns = columns()
        self.selection = .set(selection)
        self.sorting = TableSorting(sortOrder)
    }

    @MainActor
    public var body: some View {
        TableContent(values: rows._tableRows(), columns: columns._tableColumns(),
                     selection: selection, sorting: sorting)
    }
}

@available(OpenSwiftUI_v3_0, *)
struct TableSorting {
    let order: (Any?) -> SortOrder?
    let activate: (Any?) -> Void

    init<Comparator: SortComparator>(_ binding: Binding<[Comparator]>) {
        func sameColumn(_ lhs: Comparator, _ rhs: Comparator) -> Bool {
            var lhs = lhs
            var rhs = rhs
            lhs.order = .forward
            rhs.order = .forward
            return lhs == rhs
        }

        order = { candidate in
            guard let comparator = candidate as? Comparator, let current = binding.wrappedValue.first,
                  sameColumn(comparator, current) else { return nil }
            return current.order
        }
        activate = { candidate in
            guard var comparator = candidate as? Comparator else { return }
            var order = binding.wrappedValue
            if let current = order.first, sameColumn(comparator, current) {
                comparator.order = current.order == .forward ? .reverse : .forward
            }
            order.removeAll { sameColumn(comparator, $0) }
            binding.wrappedValue = [comparator] + order
        }
    }
}

@available(OpenSwiftUI_v3_0, *)
private struct TableContent<Value: Identifiable>: View {
    private struct ColumnDrag {
        let index: Int
        let delta: CGFloat
    }

    let values: [Value]
    let columns: [_TableColumnDescription<Value>]
    let selection: ListSelection<Value.ID>
    let sorting: TableSorting?

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.listAlternatesRows) private var alternatesRows
    @Environment(\.insetTableStyle) private var style
    @State private var resizedWidths: [Int: CGFloat] = [:]
    @GestureState private var drag: ColumnDrag? = nil

    init(values: [Value], columns: [_TableColumnDescription<Value>], selection: ListSelection<Value.ID>, sorting: TableSorting?) {
        self.values = values
        self.columns = columns
        self.selection = selection
        self.sorting = sorting
    }

    var body: some View {
        GeometryReader { geometry in
            let limits = columns.map(\.width)
            let appearance = TableAppearance(style: style, alternatingRows: alternatesRows)
            let baseWidths = appearance.columnWidths(limits, resized: resizedWidths, available: geometry.size.width)
            let widths = displayedWidths(baseWidths)
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(columns.indices, id: \.self) { index in
                            header(index, width: widths[index], originalWidth: baseWidths[index])
                        }
                    }
                    .padding(.horizontal, appearance.horizontalInset)
                    Divider()
                    List(selection: selection, content: ForEach(values) { row in
                        HStack(spacing: 0) {
                            ForEach(columns.indices, id: \.self) { index in
                                let column = columns[index]
                                column.makeCell(row)
                                    .frame(width: widths[index], alignment: column.alignment)
                                    .clipped()
                            }
                        }
                        .tag(row.id)
                    })
                    .environment(\.appKitListStyle, style == nil ? .automatic : AppKitListStyle(InsetListStyle()))
                    .environment(\.listAlternatesRows, appearance.alternatesRows)
                }
                .frame(width: widths.reduce(0, +) + 2 * appearance.horizontalInset, height: geometry.size.height, alignment: .topLeading)
            }
        }
        // Dragged widths are kept by column position.
        .onChange(of: columns.count) { resizedWidths = [:] }
    }

    private func displayedWidths(_ initial: [CGFloat]) -> [CGFloat] {
        guard let drag, initial.indices.contains(drag.index) else { return initial }
        var result = initial
        result[drag.index] = columns[drag.index].width.clamped(result[drag.index] + drag.delta)
        return result
    }

    private func header(_ index: Int, width: CGFloat, originalWidth: CGFloat) -> some View {
        let column = columns[index]
        return ZStack(alignment: .trailing) {
            Group {
                if let sorting, let comparator = column.comparator {
                    Button(action: { sorting.activate(comparator) }) {
                        HStack(spacing: 4) {
                            column.label
                            if let order = sorting.order(comparator) {
                                Text(verbatim: order == .forward ? "↑" : "↓")
                            }
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    column.label
                }
            }
            .padding(.horizontal, 8)
            .frame(width: width, height: 24, alignment: column.alignment)
            .clipped()

            if column.width.isResizable {
                Rectangle().fill(Color.clear)
                    .frame(width: 8, height: 24)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($drag) { value, state, _ in
                                state = ColumnDrag(index: index, delta: logicalDelta(value.translation.width))
                            }
                            .onEnded { value in
                                resizedWidths[index] = column.width.clamped(originalWidth + logicalDelta(value.translation.width))
                            }
                    )
            }
        }
    }

    private func logicalDelta(_ delta: CGFloat) -> CGFloat {
        layoutDirection == .rightToLeft ? -delta : delta
    }
}
#endif
