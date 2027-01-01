//
//  ListData.swift
//  OpenSwiftUI

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v4_0, *)
extension List {
    /// Creates a list with one row for each element, of which exactly one is selected.
    ///
    /// A click on a row selects it. No click deselects, and deleting the selected row leaves
    /// the binding at the deleted value.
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
