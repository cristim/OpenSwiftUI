// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

/// A row that shows one value in every column.
@available(OpenSwiftUI_v3_0, *)
public nonisolated struct TableRow<Value: Identifiable> {
    let value: Value

    public init(_ value: Value) {
        self.value = value
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableRow: TableRowContent {
    public typealias TableRowBody = Never
    public typealias TableRowValue = Value

    public func _tableRows() -> [_TableRowDescription<Value>] {
        [_TableRowDescription(value: value)]
    }
}

@available(OpenSwiftUI_v3_0, *)
extension ForEach: TableRowContent where Content: TableRowContent {
    public typealias TableRowBody = Never
    public typealias TableRowValue = Content.TableRowValue

    public func _tableRows() -> [_TableRowDescription<Content.TableRowValue>] {
        data.flatMap { content($0)._tableRows() }
    }
}

@available(OpenSwiftUI_v3_0, *)
extension ForEach where Content: TableRowContent {
    /// Creates the table rows of each element, identified by the key path.
    public init<V>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @TableRowBuilder<V> content: @escaping (Data.Element) -> Content
    ) where V == Content.TableRowValue {
        self.init(data, idGenerator: .keyPath(id), content: content)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension ForEach where ID == Data.Element.ID, Content: TableRowContent, Data.Element: Identifiable {
    /// Creates the table rows of each identifiable element.
    public init<V>(
        _ data: Data,
        @TableRowBuilder<V> content: @escaping (Data.Element) -> Content
    ) where V == Content.TableRowValue {
        self.init(data, idGenerator: .keyPath(\.id), content: content)
    }
}

@available(OpenSwiftUI_v5_0, *)
extension TableRowContent {
    /// Calls `action` with true when the pointer enters one of these rows and with false when it leaves.
    public func onHover(perform action: @escaping (Bool) -> Void) -> some TableRowContent<TableRowValue> {
        HoverTableRows(content: self, action: action)
    }
}

@available(OpenSwiftUI_v5_0, *)
private struct HoverTableRows<Content: TableRowContent>: TableRowContent {
    typealias TableRowBody = Never
    typealias TableRowValue = Content.TableRowValue

    let content: Content
    let action: (Bool) -> Void

    func _tableRows() -> [_TableRowDescription<TableRowValue>] {
        content._tableRows().map { row in
            var row = row
            let inner = row.onHover
            row.onHover = { isInside in
                inner?(isInside)
                action(isInside)
            }
            return row
        }
    }
}

/// One row of a table, with what its modifiers added to it.
@available(OpenSwiftUI_v3_0, *)
public nonisolated struct _TableRowDescription<Value: Identifiable>: Identifiable {
    let value: Value
    var onHover: ((Bool) -> Void)? = nil
    public var id: Value.ID { value.id }
}

/// An ordered tuple of rows produced by TableRowBuilder.
@available(OpenSwiftUI_v3_0, *)
@frozen
public nonisolated struct TupleTableRowContent<Value: Identifiable, T> {
    public typealias TableRowValue = Value

    public var value: T

    @inlinable
    internal init(_ value: T, valueType: Value.Type) {
        self.value = value
    }
}

@available(*, unavailable)
extension TupleTableRowContent: Sendable {}

@available(OpenSwiftUI_v3_0, *)
extension TupleTableRowContent: TableRowContent {
    public typealias TableRowBody = Never

    /// The rows of each element of the tuple, in order.
    @MainActor public func _tableRows() -> [_TableRowDescription<Value>] {
        var rows: [_TableRowDescription<Value>] = []
        for child in Mirror(reflecting: value).children {
            guard let element = child.value as? any TableRowContent else { continue }
            rows += Self.rows(of: element)
        }
        return rows
    }

    @MainActor private static func rows<R: TableRowContent>(of element: R) -> [_TableRowDescription<Value>] {
        element._tableRows() as? [_TableRowDescription<Value>] ?? []
    }
}

/// Constructs table rows in source order.
@available(OpenSwiftUI_v3_0, *)
@resultBuilder
public struct TableRowBuilder<Value: Identifiable> {
    public static func buildBlock<C: TableRowContent>(_ content: C) -> C where C.TableRowValue == Value {
        content
    }

    public static func buildBlock<C0: TableRowContent, C1: TableRowContent>(
        _ c0: C0, _ c1: C1
    ) -> TupleTableRowContent<Value, (C0, C1)>
    where C0.TableRowValue == Value, C1.TableRowValue == Value {
        TupleTableRowContent((c0, c1), valueType: Value.self)
    }

    public static func buildBlock<C0: TableRowContent, C1: TableRowContent, C2: TableRowContent>(
        _ c0: C0, _ c1: C1, _ c2: C2
    ) -> TupleTableRowContent<Value, (C0, C1, C2)>
    where C0.TableRowValue == Value, C1.TableRowValue == Value, C2.TableRowValue == Value {
        TupleTableRowContent((c0, c1, c2), valueType: Value.self)
    }
}
#endif
