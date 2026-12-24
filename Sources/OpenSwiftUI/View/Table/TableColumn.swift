// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import CoreGraphics
public import Foundation
public import OpenSwiftUICore

/// An alignment used for both the header and cells of a table column.
@available(OpenSwiftUI_v5_0, *)
public struct TableColumnAlignment: Sendable {
    fileprivate enum Position: Sendable { case leading, center, trailing }
    fileprivate let position: Position

    public static var automatic: Self { .leading }
    public static var leading: Self { Self(position: .leading) }
    public static var center: Self { Self(position: .center) }
    public static var trailing: Self { Self(position: .trailing) }
}

/// The column content supplied to a Table.
@available(OpenSwiftUI_v3_0, *)
@MainActor @preconcurrency
public protocol TableColumnContent<TableRowValue, TableColumnSortComparator> {
    associatedtype TableRowValue: Identifiable = TableColumnBody.TableRowValue
    associatedtype TableColumnSortComparator: SortComparator = TableColumnBody.TableColumnSortComparator
    associatedtype TableColumnBody: TableColumnContent

    @TableColumnBuilder<TableRowValue, TableColumnSortComparator>
    var tableColumnBody: TableColumnBody { get }

    func _tableColumns() -> [_TableColumnDescription<TableRowValue>]
}

@available(OpenSwiftUI_v3_0, *)
extension TableColumnContent {
    public func _tableColumns() -> [_TableColumnDescription<TableRowValue>] {
        guard let columns = tableColumnBody as? any TableColumnContent<TableRowValue, TableColumnSortComparator> else {
            return []
        }
        return columns._tableColumns()
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableColumnContent where TableColumnBody == Never {
    public var tableColumnBody: Never { preconditionFailure("Primitive table columns have no body") }
}

@available(OpenSwiftUI_v3_0, *)
extension Never: TableColumnContent {
    public typealias TableColumnBody = Never
    public typealias TableRowValue = Never
    public typealias TableColumnSortComparator = Never
}

@available(OpenSwiftUI_v5_0, *)
extension TableColumnContent {
    public func alignment(_ alignment: TableColumnAlignment) -> some TableColumnContent<TableRowValue, TableColumnSortComparator> {
        AlignedTableColumns(content: self, alignment: alignment)
    }
}

@available(OpenSwiftUI_v5_0, *)
private struct AlignedTableColumns<Content: TableColumnContent>: TableColumnContent {
    typealias TableColumnBody = Never
    typealias TableRowValue = Content.TableRowValue
    typealias TableColumnSortComparator = Content.TableColumnSortComparator

    let content: Content
    let alignment: TableColumnAlignment

    func _tableColumns() -> [_TableColumnDescription<TableRowValue>] {
        content._tableColumns().map { column in
            var column = column
            switch alignment.position {
            case .leading: column.alignment = .leading
            case .center: column.alignment = .center
            case .trailing: column.alignment = .trailing
            }
            return column
        }
    }
}

/// A header, a cell view for each row, and optional comparator.
@available(OpenSwiftUI_v3_0, *)
public nonisolated struct TableColumn<RowValue: Identifiable, Sort: SortComparator, Content: View, Label: View> {
    private let label: Label
    private let content: (RowValue) -> Content
    private let comparator: Sort?
    private var width = TableColumnWidth()

    private init(label: Label, comparator: Sort?, content: @escaping (RowValue) -> Content) {
        self.label = label
        self.comparator = comparator
        self.content = content
    }

    public func width(min: CGFloat? = nil, ideal: CGFloat? = nil, max: CGFloat? = nil) -> Self {
        var column = self
        column.width.update(minimum: min, ideal: ideal, maximum: max)
        return column
    }

    public func width(_ width: CGFloat?) -> Self {
        guard let width else { return self }
        return self.width(min: width, ideal: width, max: width)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableColumn: TableColumnContent {
    public typealias TableColumnBody = Never
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort

    @MainActor public func _tableColumns() -> [_TableColumnDescription<RowValue>] {
        [_TableColumnDescription(label: AnyView(label), makeCell: { AnyView(content($0)) },
                                 comparator: comparator, width: width)]
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableColumn where Sort == Never, Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: @escaping (RowValue) -> Content) {
        self.init(label: Text(titleKey), comparator: nil, content: content)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    /// Creates a sortable column and supplies the view content for each row.
    public init<Value: Comparable>(
        _ titleKey: LocalizedStringKey,
        value: KeyPath<RowValue, Value>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: KeyPathComparator(value), content: content)
    }

    public init<Value: Comparable>(
        _ titleKey: LocalizedStringKey,
        value: KeyPath<RowValue, Value> & Sendable,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: KeyPathComparator(value), content: content)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    /// Creates a sortable column that displays a string property as text.
    public init(
        _ titleKey: LocalizedStringKey,
        value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init(label: Text(titleKey), comparator: KeyPathComparator(value, comparator: comparator)) {
            Text(verbatim: $0[keyPath: value])
        }
    }
}

@available(OpenSwiftUI_v3_0, *)
public struct _TableColumnDescription<Row> {
    let label: AnyView
    let makeCell: @MainActor (Row) -> AnyView
    let comparator: Any?
    let width: TableColumnWidth
    var alignment: Alignment = .leading
}

/// An ordered tuple of columns produced by TableColumnBuilder.
///
/// Apps built for macOS create this value themselves from TableColumnBuilder's inlined `buildBlock`
/// functions, so it holds only the tuple of columns, as SwiftUI's public module interface declares.
@available(OpenSwiftUI_v3_0, *)
@frozen
public nonisolated struct TupleTableColumnContent<RowValue: Identifiable, Sort: SortComparator, T> {
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort

    public var value: T

    @inlinable
    internal init(_ value: T, valueType: RowValue.Type, sortType: Sort.Type) {
        self.value = value
    }
}

@available(*, unavailable)
extension TupleTableColumnContent: Sendable {}

@available(OpenSwiftUI_v3_0, *)
extension TupleTableColumnContent: TableColumnContent {
    public typealias TableColumnBody = Never

    /// The columns of each element of the tuple, in order.
    @MainActor public func _tableColumns() -> [_TableColumnDescription<RowValue>] {
        var columns: [_TableColumnDescription<RowValue>] = []
        for child in Mirror(reflecting: value).children {
            guard let element = child.value as? any TableColumnContent else { continue }
            columns += Self.columns(of: element)
        }
        return columns
    }

    @MainActor private static func columns<C: TableColumnContent>(of element: C) -> [_TableColumnDescription<RowValue>] {
        element._tableColumns() as? [_TableColumnDescription<RowValue>] ?? []
    }
}

/// Constructs table columns in source order.
@available(OpenSwiftUI_v3_0, *)
@resultBuilder
public struct TableColumnBuilder<RowValue: Identifiable, Sort: SortComparator> {
    public static func buildBlock<C: TableColumnContent>(_ content: C) -> C where C.TableRowValue == RowValue {
        content
    }

    public static func buildBlock<C0: TableColumnContent, C1: TableColumnContent>(
        _ c0: C0, _ c1: C1
    ) -> TupleTableColumnContent<RowValue, Sort, (C0, C1)>
    where C0.TableRowValue == RowValue, C1.TableRowValue == RowValue {
        TupleTableColumnContent((c0, c1), valueType: RowValue.self, sortType: Sort.self)
    }

    public static func buildBlock<C0: TableColumnContent, C1: TableColumnContent, C2: TableColumnContent>(
        _ c0: C0, _ c1: C1, _ c2: C2
    ) -> TupleTableColumnContent<RowValue, Sort, (C0, C1, C2)>
    where C0.TableRowValue == RowValue, C1.TableRowValue == RowValue, C2.TableRowValue == RowValue {
        TupleTableColumnContent((c0, c1, c2), valueType: RowValue.self, sortType: Sort.self)
    }
}
#endif
