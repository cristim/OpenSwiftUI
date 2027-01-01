//
//  ListData.swift
//  OpenSwiftUI

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
extension List {
    /// Creates a list with one row for each element, of which any number can be selected.
    nonisolated public init<Data, RowContent>(
        _ data: Data,
        selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, Data.Element.ID, RowContent>,
        Data: RandomAccessCollection, RowContent: View, Data.Element: Identifiable {
        self.init(selection: selection.map(ListSelection.set) ?? .unselectable,
                  content: ForEach(data, content: rowContent))
    }

    /// Creates a list with one row for each element, of which at most one can be selected.
    nonisolated public init<Data, RowContent>(
        _ data: Data,
        selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, Data.Element.ID, RowContent>,
        Data: RandomAccessCollection, RowContent: View, Data.Element: Identifiable {
        self.init(selection: selection.map(ListSelection.optional) ?? .unselectable,
                  content: ForEach(data, content: rowContent))
    }

    /// Creates a list with one row for each element, of which exactly one is selected.
    ///
    /// A click on a row selects it. No click deselects, and deleting the selected row leaves
    /// the binding at the deleted value.
    @available(OpenSwiftUI_v4_0, *)
    @_disfavoredOverload
    nonisolated public init<Data, RowContent>(
        _ data: Data,
        selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, Data.Element.ID, RowContent>,
        Data: RandomAccessCollection, RowContent: View, Data.Element: Identifiable {
        self.init(selection: .required(selection), content: ForEach(data, content: rowContent))
    }
}
#endif
