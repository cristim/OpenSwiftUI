// Copyright (C) 2026 Lubos Dolezel

import OpenSwiftUICore

enum ListSelection<Value: Hashable> {
    case unselectable
    case set(Binding<Set<Value>>)
    case optional(Binding<Value?>)
    case required(Binding<Value>)

    var isSelectable: Bool {
        if case .unselectable = self { false } else { true }
    }

    func contains(_ value: Value) -> Bool {
        switch self {
        case .unselectable: false
        case let .set(binding): binding.wrappedValue.contains(value)
        case let .optional(binding): binding.wrappedValue == value
        case let .required(binding): binding.wrappedValue == value
        }
    }

    /// Deselects everything, where the binding allows nothing to be selected.
    func clear() {
        switch self {
        case let .set(binding): binding.wrappedValue = []
        case let .optional(binding): binding.wrappedValue = nil
        case .unselectable, .required: break
        }
    }

    var values: Set<Value> {
        switch self {
        case .unselectable: []
        case let .set(binding): binding.wrappedValue
        case let .optional(binding): binding.wrappedValue.map { [$0] } ?? []
        case let .required(binding): [binding.wrappedValue]
        }
    }

    /// Applies a click on a row and returns the anchor for the next shift-click.
    func click(_ value: Value, rows: [Value], anchor: Value?, extending: Bool, toggling: Bool) -> Value {
        switch self {
        case .unselectable:
            break
        case let .set(binding):
            let result = ListSelectionUpdate.apply(
                value, rows: rows, selection: binding.wrappedValue,
                anchor: anchor, extending: extending, toggling: toggling
            )
            binding.wrappedValue = result.selection
            return result.anchor
        case let .optional(binding):
            binding.wrappedValue = toggling && binding.wrappedValue == value ? nil : value
        case let .required(binding):
            binding.wrappedValue = value
        }
        return value
    }
}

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
