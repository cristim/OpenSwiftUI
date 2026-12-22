// Copyright (C) 2026 Lubos Dolezel

enum ListSelectionUpdate {
    static func apply<Value: Hashable>(
        _ value: Value, rows: [Value], selection: Set<Value>,
        anchor: Value?, extending: Bool, toggling: Bool
    ) -> (selection: Set<Value>, anchor: Value) {
        if extending, let anchor,
           let first = rows.firstIndex(of: anchor), let last = rows.firstIndex(of: value) {
            let selected = Set(rows[min(first, last)...max(first, last)])
            return (toggling ? selection.union(selected) : selected, anchor)
        }
        if toggling {
            var selected = selection
            if selected.remove(value) == nil {
                selected.insert(value)
            }
            return (selected, value)
        }
        return ([value], value)
    }
}
